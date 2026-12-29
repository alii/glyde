import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import glyde/field.{type Field, Absent, Present}
import glyde/flags.{type Flags}
import glyde/id
import glyde/rest/body
import glyde/wire

pub type Attachment {
  Attachment(
    id: id.AttachmentId,
    filename: String,
    title: Option(String),
    description: Option(String),
    content_type: Option(String),
    size: Int,
    url: String,
    proxy_url: String,
    dimensions: Option(Dimensions),
    placeholder: Option(Placeholder),
    ephemeral: Bool,
    duration_secs: Option(Float),
    waveform: Option(String),
    flags: AttachmentFlags,
  )
}

pub type Dimensions {
  Dimensions(width: Int, height: Int)
}

pub type Placeholder {
  Placeholder(hash: String, version: Int)
}

pub fn dimensions_field(
  next: fn(Option(Dimensions)) -> Decoder(a),
) -> Decoder(a) {
  use width <- wire.opt_field("width", wire.integer())
  use height <- wire.opt_field("height", wire.integer())
  next(case width, height {
    Some(width), Some(height) -> Some(Dimensions(width:, height:))
    _, _ -> None
  })
}

pub fn placeholder_field(
  next: fn(Option(Placeholder)) -> Decoder(a),
) -> Decoder(a) {
  use hash <- wire.opt_field("placeholder", decode.string)
  use version <- wire.int_field("placeholder_version", 1)
  next(option.map(hash, fn(hash) { Placeholder(hash:, version:) }))
}

pub type AttachmentFlags =
  Flags(AttachmentFlag)

pub type AttachmentFlag {
  IsClip
  IsThumbnail
  IsRemix
  IsSpoiler
  IsAnimated
  ContainsExplicitContent
  ContainsGoreContent
  ContainsSelfHarmContent
}

fn attachment_flag_bit(flag: AttachmentFlag) -> Int {
  case flag {
    IsClip -> 1
    IsThumbnail -> 2
    IsRemix -> 4
    IsSpoiler -> 8
    IsAnimated -> 32
    ContainsExplicitContent -> 16
    ContainsGoreContent -> 64
    ContainsSelfHarmContent -> 128
  }
}

pub fn has_flag(bits: AttachmentFlags, flag: AttachmentFlag) -> Bool {
  flags.has_bit(bits, attachment_flag_bit(flag))
}

pub fn decoder() -> Decoder(Attachment) {
  use id <- decode.field("id", id.decoder())
  use filename <- wire.string_field("filename", "")
  use title <- wire.opt_field("title", decode.string)
  use description <- wire.opt_field("description", decode.string)
  use content_type <- wire.opt_field("content_type", decode.string)
  use size <- wire.int_field("size", 0)
  use url <- wire.string_field("url", "")
  use proxy_url <- wire.string_field("proxy_url", "")
  use dimensions <- dimensions_field
  use placeholder <- placeholder_field
  use ephemeral <- wire.flag_field("ephemeral", False)
  use duration_secs <- wire.opt_field("duration_secs", wire.number())
  use waveform <- wire.opt_field("waveform", decode.string)
  use flags <- wire.enum_field("flags", flags.from_int)
  decode.success(Attachment(
    id:,
    filename:,
    title:,
    description:,
    content_type:,
    size:,
    url:,
    proxy_url:,
    dimensions:,
    placeholder:,
    ephemeral:,
    duration_secs:,
    waveform:,
    flags:,
  ))
}

const spoiler_prefix = "SPOILER_"

pub type File {
  File(
    filename: String,
    content_type: String,
    data: BitArray,
    description: Option(String),
    title: Option(String),
    spoiler: Bool,
    voice: Option(Voice),
  )
}

pub type Voice {
  Voice(duration_secs: Float, waveform: String)
}

pub fn file(
  filename filename: String,
  content_type content_type: String,
  data data: BitArray,
) -> File {
  File(
    filename: bare_name(filename),
    content_type: content_type,
    data: data,
    description: None,
    title: None,
    spoiler: string.starts_with(filename, spoiler_prefix),
    voice: None,
  )
}

pub fn described(a_file: File, alt: String) -> File {
  File(..a_file, description: Some(alt))
}

pub fn spoilered(a_file: File) -> File {
  File(..a_file, spoiler: True)
}

pub fn voice_message(
  a_file: File,
  duration_secs duration_secs: Float,
  waveform waveform: String,
) -> File {
  File(..a_file, voice: Some(Voice(duration_secs:, waveform:)))
}

pub type KeptAttachment {
  KeptAttachment(
    id: id.AttachmentId,
    description: Option(String),
    title: Option(String),
  )
}

pub fn keep(id: id.AttachmentId) -> KeptAttachment {
  KeptAttachment(id: id, description: None, title: None)
}

pub type EditAttachments {
  KeepAttachments

  SetAttachments(keep: List(KeptAttachment), add: List(File))
}

pub fn attachments_field(edit: EditAttachments) -> Field(Json) {
  case edit {
    KeepAttachments -> Absent
    SetAttachments(keep:, add:) -> Present(attachments_to_json(keep, add))
  }
}

pub fn new_attachments_field(files: List(File)) -> Field(Json) {
  case files {
    [] -> Absent
    _ -> Present(attachments_to_json([], files))
  }
}

pub fn added_files(edit: EditAttachments) -> List(File) {
  case edit {
    KeepAttachments -> []
    SetAttachments(add:, ..) -> add
  }
}

fn attachments_to_json(kept: List(KeptAttachment), files: List(File)) -> Json {
  json.preprocessed_array(list.append(
    list.map(kept, kept_to_json),
    list.index_map(files, file_to_json),
  ))
}

pub fn parts(files: List(File)) -> List(body.File) {
  list.map(files, fn(a_file) {
    body.File(
      filename: wire_filename(a_file),
      content_type: a_file.content_type,
      data: a_file.data,
    )
  })
}

pub fn wire_filename(a_file: File) -> String {
  case a_file.spoiler {
    True -> spoiler_prefix <> bare_name(a_file.filename)
    False -> bare_name(a_file.filename)
  }
}

fn bare_name(filename: String) -> String {
  case string.starts_with(filename, spoiler_prefix) {
    True -> string.drop_start(filename, string.length(spoiler_prefix))
    False -> filename
  }
}

fn kept_to_json(kept: KeptAttachment) -> Json {
  wire.object([
    #("id", Present(id.to_json(kept.id))),
    #("description", wire.put(wire.opt(kept.description), json.string)),
    #("title", wire.put(wire.opt(kept.title), json.string)),
  ])
}

fn file_to_json(a_file: File, index: Int) -> Json {
  wire.object([
    #("id", Present(json.int(index))),
    #("filename", Present(json.string(wire_filename(a_file)))),
    #("description", wire.put(wire.opt(a_file.description), json.string)),
    #("title", wire.put(wire.opt(a_file.title), json.string)),
    #("duration_secs", case a_file.voice {
      Some(Voice(duration_secs:, ..)) ->
        Present(wire.number_json(duration_secs))
      None -> Absent
    }),
    #("waveform", case a_file.voice {
      Some(Voice(waveform:, ..)) -> Present(json.string(waveform))
      None -> Absent
    }),
  ])
}
