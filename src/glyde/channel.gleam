import gleam/dynamic/decode.{type Decoder}
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None}
import glyde/api
import glyde/field.{type Field, Absent, Present}
import glyde/flags.{type Flags}
import glyde/id
import glyde/member
import glyde/permissions.{type Permissions}
import glyde/rest.{type Call}
import glyde/rest/body.{type Body}
import glyde/rest/query
import glyde/rest/seg
import glyde/user
import glyde/wire

pub type Channel {
  Channel(
    id: id.ChannelId,
    type_: Result(ChannelType, Int),
    guild_id: Option(id.GuildId),
    position: Option(Int),
    permission_overwrites: Option(List(PermissionOverwrite)),
    name: Option(String),
    topic: Option(String),
    nsfw: Option(Bool),
    last_message_id: Option(id.MessageId),
    bitrate: Option(Int),
    user_limit: Option(Int),
    rate_limit_per_user: Option(Int),
    recipients: Option(List(user.User)),
    icon: Option(String),
    owner_id: Option(id.UserId),
    application_id: Option(id.ApplicationId),
    managed: Option(Bool),
    parent_id: Option(id.ChannelId),
    last_pin_timestamp: Option(String),
    rtc_region: Option(String),
    video_quality_mode: Option(Result(VideoQualityMode, Int)),
    message_count: Option(Int),
    member_count: Option(Int),
    thread_metadata: Option(ThreadMetadata),
    member: Option(ThreadMember),
    default_auto_archive_duration: Option(
      Result(ThreadAutoArchiveDuration, Int),
    ),
    permissions: Option(permissions.Effective),
    flags: Option(ChannelFlags),
    total_message_sent: Option(Int),
    default_thread_rate_limit_per_user: Option(Int),
    newly_created: Option(Bool),
  )
}

pub type ChannelType {
  GuildText
  Dm
  GuildVoice
  GroupDm
  GuildCategory
  GuildAnnouncement
  AnnouncementThread
  PublicThread
  PrivateThread
  GuildStageVoice
  GuildDirectory
  GuildForum
  GuildMedia
}

pub type OverwriteType {
  RoleOverwrite
  MemberOverwrite
}

pub type VideoQualityMode {
  AutoQuality
  FullQuality
}

pub type ThreadAutoArchiveDuration {
  OneHour
  OneDay
  ThreeDays
  OneWeek
}

pub type PermissionOverwrite {
  PermissionOverwrite(
    id: id.OverwriteId,
    type_: Result(OverwriteType, Int),
    allow: permissions.Permissions,
    deny: permissions.Permissions,
  )
}

pub type ThreadMetadata {
  ThreadMetadata(
    archived: Bool,
    auto_archive_duration: Result(ThreadAutoArchiveDuration, Int),
    archive_timestamp: String,
    locked: Bool,
    invitable: Option(Bool),
    create_timestamp: Option(String),
  )
}

pub type ThreadMember {
  ThreadMember(
    id: Option(id.ChannelId),
    user_id: Option(id.UserId),
    join_timestamp: String,
    flags: Int,
    member: Option(member.GuildMember),
  )
}

pub type ThreadList {
  ThreadList(
    threads: List(Channel),
    members: List(ThreadMember),
    has_more: Bool,
  )
}

pub type ActiveThreads {
  ActiveThreads(threads: List(Channel), members: List(ThreadMember))
}

pub type ChannelFlags =
  Flags(ChannelFlag)

pub type ChannelFlag {
  Pinned
  RequireTag
  HideMediaDownloadOptions
  ChannelObfuscated
  IsSpoilerChannel
}

fn channel_flag_bit(flag: ChannelFlag) -> Int {
  case flag {
    Pinned -> 2
    RequireTag -> 16
    HideMediaDownloadOptions -> 32_768
    ChannelObfuscated -> 131_072
    IsSpoilerChannel -> 2_097_152
  }
}

pub const no_channel_flags: ChannelFlags = flags.none

pub fn channel_flags(of chosen: List(ChannelFlag)) -> ChannelFlags {
  list.fold(chosen, no_channel_flags, with_flag)
}

pub fn has_flag(bits: ChannelFlags, flag: ChannelFlag) -> Bool {
  flags.has_bit(bits, channel_flag_bit(flag))
}

pub fn with_flag(bits: ChannelFlags, flag: ChannelFlag) -> ChannelFlags {
  flags.set_bit(bits, channel_flag_bit(flag))
}

pub fn without_flag(bits: ChannelFlags, flag: ChannelFlag) -> ChannelFlags {
  flags.clear_bit(bits, channel_flag_bit(flag))
}

pub fn is_thread(type_: ChannelType) -> Bool {
  case type_ {
    AnnouncementThread | PublicThread | PrivateThread -> True
    GuildText
    | Dm
    | GuildVoice
    | GroupDm
    | GuildCategory
    | GuildAnnouncement
    | GuildStageVoice
    | GuildDirectory
    | GuildForum
    | GuildMedia -> False
  }
}

pub fn is_dm(type_: ChannelType) -> Bool {
  case type_ {
    Dm | GroupDm -> True
    GuildText
    | GuildVoice
    | GuildCategory
    | GuildAnnouncement
    | AnnouncementThread
    | PublicThread
    | PrivateThread
    | GuildStageVoice
    | GuildDirectory
    | GuildForum
    | GuildMedia -> False
  }
}

pub fn is_textable(type_: ChannelType) -> Bool {
  case type_ {
    GuildText
    | Dm
    | GroupDm
    | GuildAnnouncement
    | GuildVoice
    | GuildStageVoice
    | AnnouncementThread
    | PublicThread
    | PrivateThread -> True
    GuildCategory | GuildDirectory | GuildForum | GuildMedia -> False
  }
}

pub fn is_voice(type_: ChannelType) -> Bool {
  case type_ {
    GuildVoice | GuildStageVoice -> True
    GuildText
    | Dm
    | GroupDm
    | GuildCategory
    | GuildAnnouncement
    | AnnouncementThread
    | PublicThread
    | PrivateThread
    | GuildDirectory
    | GuildForum
    | GuildMedia -> False
  }
}

pub fn is_thread_only(type_: ChannelType) -> Bool {
  case type_ {
    GuildForum | GuildMedia -> True
    GuildText
    | Dm
    | GuildVoice
    | GroupDm
    | GuildCategory
    | GuildAnnouncement
    | AnnouncementThread
    | PublicThread
    | PrivateThread
    | GuildStageVoice
    | GuildDirectory -> False
  }
}

pub type OverwriteTarget {
  RoleTarget(id.RoleId)
  MemberTarget(id.UserId)
}

pub fn overwrite_target(
  overwrite: PermissionOverwrite,
) -> Result(OverwriteTarget, Int) {
  case overwrite.type_ {
    Ok(RoleOverwrite) -> Ok(RoleTarget(id.retag(overwrite.id, to: id.role)))
    Ok(MemberOverwrite) -> Ok(MemberTarget(id.retag(overwrite.id, to: id.user)))
    Error(unknown) -> Error(unknown)
  }
}

pub fn channel_type_from_int(value: Int) -> Result(ChannelType, Int) {
  case value {
    0 -> Ok(GuildText)
    1 -> Ok(Dm)
    2 -> Ok(GuildVoice)
    3 -> Ok(GroupDm)
    4 -> Ok(GuildCategory)
    5 -> Ok(GuildAnnouncement)
    10 -> Ok(AnnouncementThread)
    11 -> Ok(PublicThread)
    12 -> Ok(PrivateThread)
    13 -> Ok(GuildStageVoice)
    14 -> Ok(GuildDirectory)
    15 -> Ok(GuildForum)
    16 -> Ok(GuildMedia)
    unknown -> Error(unknown)
  }
}

pub fn channel_type_to_int(value: ChannelType) -> Int {
  case value {
    GuildText -> 0
    Dm -> 1
    GuildVoice -> 2
    GroupDm -> 3
    GuildCategory -> 4
    GuildAnnouncement -> 5
    AnnouncementThread -> 10
    PublicThread -> 11
    PrivateThread -> 12
    GuildStageVoice -> 13
    GuildDirectory -> 14
    GuildForum -> 15
    GuildMedia -> 16
  }
}

pub fn channel_type_decoder() -> Decoder(Result(ChannelType, Int)) {
  wire.integer() |> decode.map(channel_type_from_int)
}

pub fn channel_type_to_json(value: ChannelType) -> Json {
  json.int(channel_type_to_int(value))
}

pub fn overwrite_type_from_int(value: Int) -> Result(OverwriteType, Int) {
  case value {
    0 -> Ok(RoleOverwrite)
    1 -> Ok(MemberOverwrite)
    unknown -> Error(unknown)
  }
}

pub fn overwrite_type_to_int(value: OverwriteType) -> Int {
  case value {
    RoleOverwrite -> 0
    MemberOverwrite -> 1
  }
}

pub fn overwrite_type_decoder() -> Decoder(Result(OverwriteType, Int)) {
  wire.integer() |> decode.map(overwrite_type_from_int)
}

pub fn overwrite_type_to_json(value: OverwriteType) -> Json {
  json.int(overwrite_type_to_int(value))
}

pub fn video_quality_mode_from_int(
  value: Int,
) -> Result(VideoQualityMode, Int) {
  case value {
    1 -> Ok(AutoQuality)
    2 -> Ok(FullQuality)
    unknown -> Error(unknown)
  }
}

pub fn video_quality_mode_to_int(value: VideoQualityMode) -> Int {
  case value {
    AutoQuality -> 1
    FullQuality -> 2
  }
}

pub fn video_quality_mode_to_json(value: VideoQualityMode) -> Json {
  json.int(video_quality_mode_to_int(value))
}

pub fn auto_archive_duration_from_int(
  value: Int,
) -> Result(ThreadAutoArchiveDuration, Int) {
  case value {
    60 -> Ok(OneHour)
    1440 -> Ok(OneDay)
    4320 -> Ok(ThreeDays)
    10_080 -> Ok(OneWeek)
    unknown -> Error(unknown)
  }
}

pub fn auto_archive_duration_to_int(value: ThreadAutoArchiveDuration) -> Int {
  case value {
    OneHour -> 60
    OneDay -> 1440
    ThreeDays -> 4320
    OneWeek -> 10_080
  }
}

pub fn auto_archive_duration_to_json(value: ThreadAutoArchiveDuration) -> Json {
  json.int(auto_archive_duration_to_int(value))
}

pub fn permission_overwrite_decoder() -> Decoder(PermissionOverwrite) {
  use id <- decode.field("id", id.decoder())
  use type_ <- decode.field("type", overwrite_type_decoder())
  use allow <- decode.field("allow", permissions.decoder())
  use deny <- decode.field("deny", permissions.decoder())
  decode.success(PermissionOverwrite(id:, type_:, allow:, deny:))
}

pub fn thread_metadata_decoder() -> Decoder(ThreadMetadata) {
  use archived <- wire.flag_field("archived", False)
  use auto_archive_duration <- wire.kind_field(
    "auto_archive_duration",
    auto_archive_duration_from_int,
  )
  use archive_timestamp <- wire.string_field("archive_timestamp", "")
  use locked <- wire.flag_field("locked", False)
  use invitable <- wire.opt_field("invitable", decode.bool)
  use create_timestamp <- wire.opt_field("create_timestamp", decode.string)
  decode.success(ThreadMetadata(
    archived:,
    auto_archive_duration:,
    archive_timestamp:,
    locked:,
    invitable:,
    create_timestamp:,
  ))
}

pub fn thread_member_decoder() -> Decoder(ThreadMember) {
  use id <- wire.opt_field("id", id.decoder())
  use user_id <- wire.opt_field("user_id", id.decoder())
  use join_timestamp <- wire.string_field("join_timestamp", "")
  use flags <- wire.int_field("flags", 0)
  use member <- wire.opt_field("member", member.decoder())
  decode.success(ThreadMember(id:, user_id:, join_timestamp:, flags:, member:))
}

pub fn decoder() -> Decoder(Channel) {
  use id <- decode.field("id", id.decoder())
  use type_ <- wire.kind_field("type", channel_type_from_int)
  use guild_id <- wire.opt_field("guild_id", id.decoder())
  use position <- wire.opt_field("position", wire.integer())
  use permission_overwrites <- wire.opt_field(
    "permission_overwrites",
    decode.list(permission_overwrite_decoder()),
  )
  use name <- wire.opt_field("name", decode.string)
  use topic <- wire.opt_field("topic", decode.string)
  use nsfw <- wire.opt_field("nsfw", decode.bool)
  use last_message_id <- wire.opt_field("last_message_id", id.decoder())
  use bitrate <- wire.opt_field("bitrate", wire.integer())
  use user_limit <- wire.opt_field("user_limit", wire.integer())
  use rate_limit_per_user <- wire.opt_field(
    "rate_limit_per_user",
    wire.integer(),
  )
  use recipients <- wire.opt_field("recipients", decode.list(user.decoder()))
  use icon <- wire.opt_field("icon", decode.string)
  use owner_id <- wire.opt_field("owner_id", id.decoder())
  use application_id <- wire.opt_field("application_id", id.decoder())
  use managed <- wire.opt_field("managed", decode.bool)
  use parent_id <- wire.opt_field("parent_id", id.decoder())
  use last_pin_timestamp <- wire.opt_field("last_pin_timestamp", decode.string)
  use rtc_region <- wire.opt_field("rtc_region", decode.string)
  use video_quality_mode <- wire.known_field(
    "video_quality_mode",
    video_quality_mode_from_int,
  )
  use message_count <- wire.opt_field("message_count", wire.integer())
  use member_count <- wire.opt_field("member_count", wire.integer())
  use thread_metadata <- wire.opt_field(
    "thread_metadata",
    thread_metadata_decoder(),
  )
  use member <- wire.opt_field("member", thread_member_decoder())
  use default_auto_archive_duration <- wire.known_field(
    "default_auto_archive_duration",
    auto_archive_duration_from_int,
  )
  use permissions <- wire.opt_field(
    "permissions",
    permissions.effective_decoder(),
  )
  use channel_flags <- wire.opt_field("flags", flags.decoder())
  use total_message_sent <- wire.opt_field("total_message_sent", wire.integer())
  use default_thread_rate_limit_per_user <- wire.opt_field(
    "default_thread_rate_limit_per_user",
    wire.integer(),
  )
  use newly_created <- wire.opt_field("newly_created", decode.bool)
  decode.success(Channel(
    id:,
    type_:,
    guild_id:,
    position:,
    permission_overwrites:,
    name:,
    topic:,
    nsfw:,
    last_message_id:,
    bitrate:,
    user_limit:,
    rate_limit_per_user:,
    recipients:,
    icon:,
    owner_id:,
    application_id:,
    managed:,
    parent_id:,
    last_pin_timestamp:,
    rtc_region:,
    video_quality_mode:,
    message_count:,
    member_count:,
    thread_metadata:,
    member:,
    default_auto_archive_duration:,
    permissions:,
    flags: channel_flags,
    total_message_sent:,
    default_thread_rate_limit_per_user:,
    newly_created:,
  ))
}

pub fn thread_list_decoder() -> Decoder(ThreadList) {
  use threads <- wire.list_field("threads", decoder())
  use members <- wire.list_field("members", thread_member_decoder())
  use has_more <- wire.flag_field("has_more", False)
  decode.success(ThreadList(threads:, members:, has_more:))
}

pub fn active_threads_decoder() -> Decoder(ActiveThreads) {
  use threads <- wire.list_field("threads", decoder())
  use members <- wire.list_field("members", thread_member_decoder())
  decode.success(ActiveThreads(threads:, members:))
}

pub opaque type TimeCursor {
  TimeCursor(timestamp: String)
}

pub fn archived_at(thread: ThreadMetadata) -> TimeCursor {
  TimeCursor(thread.archive_timestamp)
}

pub fn at_time(iso8601: String) -> TimeCursor {
  TimeCursor(iso8601)
}

pub fn time_cursor_value(cursor: TimeCursor) -> String {
  cursor.timestamp
}

pub type CreatableChannelType {
  TextChannel
  VoiceChannel
  CategoryChannel
  AnnouncementChannel
  StageChannel
  ForumChannel
  MediaChannel
}

pub type ChannelConversion {
  ToText
  ToAnnouncement
}

pub opaque type OverwriteBody {
  OverwriteBody(
    id: id.OverwriteId,
    type_: Result(OverwriteType, Int),
    allow: Permissions,
    deny: Permissions,
  )
}

pub fn role_overwrite(role: id.RoleId) -> OverwriteBody {
  OverwriteBody(
    id: id.retag(role, to: id.overwrite),
    type_: Ok(RoleOverwrite),
    allow: permissions.none(),
    deny: permissions.none(),
  )
}

pub fn member_overwrite(user: id.UserId) -> OverwriteBody {
  OverwriteBody(
    id: id.retag(user, to: id.overwrite),
    type_: Ok(MemberOverwrite),
    allow: permissions.none(),
    deny: permissions.none(),
  )
}

pub fn overwrite_from(overwrite: PermissionOverwrite) -> OverwriteBody {
  OverwriteBody(
    id: overwrite.id,
    type_: overwrite.type_,
    allow: overwrite.allow,
    deny: overwrite.deny,
  )
}

pub fn allowing(body: OverwriteBody, allow: Permissions) -> OverwriteBody {
  OverwriteBody(..body, allow: allow)
}

pub fn denying(body: OverwriteBody, deny: Permissions) -> OverwriteBody {
  OverwriteBody(..body, deny: deny)
}

pub fn overwrite_id(body: OverwriteBody) -> id.OverwriteId {
  body.id
}

pub fn overwrite_body_to_json(payload: OverwriteBody) -> Json {
  json.object([#("id", id.to_json(payload.id)), ..overwrite_fields(payload)])
}

pub fn overwrite_permissions_body(payload: OverwriteBody) -> Body {
  body.json(overwrite_fields(payload))
}

fn overwrite_fields(payload: OverwriteBody) -> List(#(String, Json)) {
  [
    #("type", wire.kind_json(payload.type_, overwrite_type_to_int)),
    #("allow", permissions.to_json(payload.allow)),
    #("deny", permissions.to_json(payload.deny)),
  ]
}

pub type CreateChannel {
  CreateChannel(
    name: String,
    type_: Option(CreatableChannelType),
    topic: Option(String),
    bitrate: Option(Int),
    user_limit: Option(Int),
    rate_limit_per_user: Option(Int),
    position: Option(Int),
    permission_overwrites: Option(List(OverwriteBody)),
    parent_id: Option(id.ChannelId),
    nsfw: Option(Bool),
    rtc_region: Option(String),
    video_quality_mode: Option(VideoQualityMode),
    default_auto_archive_duration: Option(ThreadAutoArchiveDuration),
    default_thread_rate_limit_per_user: Option(Int),
    require_tag: Option(Bool),
    hide_media_download_options: Option(Bool),
  )
}

pub fn create_channel(name: String) -> CreateChannel {
  CreateChannel(
    name: name,
    type_: None,
    topic: None,
    bitrate: None,
    user_limit: None,
    rate_limit_per_user: None,
    position: None,
    permission_overwrites: None,
    parent_id: None,
    nsfw: None,
    rtc_region: None,
    video_quality_mode: None,
    default_auto_archive_duration: None,
    default_thread_rate_limit_per_user: None,
    require_tag: None,
    hide_media_download_options: None,
  )
}

pub fn create_channel_body(payload: CreateChannel) -> Body {
  body.json(
    wire.entries([
      #("name", Present(json.string(payload.name))),
      #("type", wire.put(wire.opt(payload.type_), creatable_type_to_json)),
      #("topic", wire.put(wire.opt(payload.topic), json.string)),
      #("bitrate", wire.put(wire.opt(payload.bitrate), json.int)),
      #("user_limit", wire.put(wire.opt(payload.user_limit), json.int)),
      #("rate_limit_per_user", seconds(wire.opt(payload.rate_limit_per_user))),
      #("position", wire.put(wire.opt(payload.position), json.int)),
      #(
        "permission_overwrites",
        overwrites(wire.opt(payload.permission_overwrites)),
      ),
      #("parent_id", wire.put(wire.opt(payload.parent_id), id.to_json)),
      #("nsfw", wire.put(wire.opt(payload.nsfw), json.bool)),
      #("rtc_region", wire.put(wire.opt(payload.rtc_region), json.string)),
      #("video_quality_mode", quality(wire.opt(payload.video_quality_mode))),
      #(
        "default_auto_archive_duration",
        archive(wire.opt(payload.default_auto_archive_duration)),
      ),
      #(
        "default_thread_rate_limit_per_user",
        seconds(wire.opt(payload.default_thread_rate_limit_per_user)),
      ),
      #(
        "flags",
        settable_flags_field(
          payload.require_tag,
          payload.hide_media_download_options,
        ),
      ),
    ]),
  )
}

pub type EditGuildChannel {
  EditGuildChannel(
    name: Option(String),
    type_: Option(ChannelConversion),
    position: Field(Int),
    topic: Field(String),
    nsfw: Field(Bool),
    rate_limit_per_user: Field(Int),
    bitrate: Field(Int),
    user_limit: Field(Int),
    permission_overwrites: Field(List(OverwriteBody)),
    parent_id: Field(id.ChannelId),
    rtc_region: Field(String),
    video_quality_mode: Field(VideoQualityMode),
    default_auto_archive_duration: Field(ThreadAutoArchiveDuration),
    default_thread_rate_limit_per_user: Option(Int),
    require_tag: Option(Bool),
    hide_media_download_options: Option(Bool),
  )
}

pub fn edit_guild_channel() -> EditGuildChannel {
  EditGuildChannel(
    name: None,
    type_: None,
    position: Absent,
    topic: Absent,
    nsfw: Absent,
    rate_limit_per_user: Absent,
    bitrate: Absent,
    user_limit: Absent,
    permission_overwrites: Absent,
    parent_id: Absent,
    rtc_region: Absent,
    video_quality_mode: Absent,
    default_auto_archive_duration: Absent,
    default_thread_rate_limit_per_user: None,
    require_tag: None,
    hide_media_download_options: None,
  )
}

pub fn edit_guild_channel_body(payload: EditGuildChannel) -> Body {
  body.json(
    wire.entries([
      #("name", wire.put(wire.opt(payload.name), json.string)),
      #("type", wire.put(wire.opt(payload.type_), conversion_to_json)),
      #("position", wire.put(payload.position, json.int)),
      #("topic", wire.put(payload.topic, json.string)),
      #("nsfw", wire.put(payload.nsfw, json.bool)),
      #("rate_limit_per_user", seconds(payload.rate_limit_per_user)),
      #("bitrate", wire.put(payload.bitrate, json.int)),
      #("user_limit", wire.put(payload.user_limit, json.int)),
      #("permission_overwrites", overwrites(payload.permission_overwrites)),
      #("parent_id", wire.put(payload.parent_id, id.to_json)),
      #("rtc_region", wire.put(payload.rtc_region, json.string)),
      #("video_quality_mode", quality(payload.video_quality_mode)),
      #(
        "default_auto_archive_duration",
        archive(payload.default_auto_archive_duration),
      ),
      #(
        "default_thread_rate_limit_per_user",
        seconds(wire.opt(payload.default_thread_rate_limit_per_user)),
      ),
      #(
        "flags",
        settable_flags_field(
          payload.require_tag,
          payload.hide_media_download_options,
        ),
      ),
    ]),
  )
}

pub fn edits_name_or_topic(payload: EditGuildChannel) -> Bool {
  payload.name != None || !field.is_absent(payload.topic)
}

pub type EditThread {
  EditThread(
    name: Option(String),
    archived: Option(Bool),
    auto_archive_duration: Option(ThreadAutoArchiveDuration),
    locked: Option(Bool),
    invitable: Option(Bool),
    rate_limit_per_user: Field(Int),
    pinned: Option(Bool),
  )
}

pub fn new_edit_thread() -> EditThread {
  EditThread(
    name: None,
    archived: None,
    auto_archive_duration: None,
    locked: None,
    invitable: None,
    rate_limit_per_user: Absent,
    pinned: None,
  )
}

pub fn edit_thread_body(payload: EditThread) -> Body {
  body.json(
    wire.entries([
      #("name", wire.put(wire.opt(payload.name), json.string)),
      #("archived", wire.put(wire.opt(payload.archived), json.bool)),
      #(
        "auto_archive_duration",
        archive(wire.opt(payload.auto_archive_duration)),
      ),
      #("locked", wire.put(wire.opt(payload.locked), json.bool)),
      #("invitable", wire.put(wire.opt(payload.invitable), json.bool)),
      #("rate_limit_per_user", seconds(payload.rate_limit_per_user)),
      #("flags", wire.put(wire.opt(payload.pinned), pinned_to_json)),
    ]),
  )
}

pub type CreateThreadFromMessage {
  CreateThreadFromMessage(
    name: String,
    auto_archive_duration: Option(ThreadAutoArchiveDuration),
    rate_limit_per_user: Option(Int),
  )
}

pub fn create_thread_from_message(name: String) -> CreateThreadFromMessage {
  CreateThreadFromMessage(
    name: name,
    auto_archive_duration: None,
    rate_limit_per_user: None,
  )
}

pub fn create_thread_from_message_body(
  payload: CreateThreadFromMessage,
) -> Body {
  body.json(
    wire.entries([
      #("name", Present(json.string(payload.name))),
      #(
        "auto_archive_duration",
        archive(wire.opt(payload.auto_archive_duration)),
      ),
      #("rate_limit_per_user", seconds(wire.opt(payload.rate_limit_per_user))),
    ]),
  )
}

pub type ThreadKind {
  AsPublicThread
  AsPrivateThread
  AsAnnouncementThread
}

fn thread_kind_int(kind: ThreadKind) -> Int {
  case kind {
    AsAnnouncementThread -> 10
    AsPublicThread -> 11
    AsPrivateThread -> 12
  }
}

pub type CreateThread {
  CreateThread(
    name: String,
    type_: ThreadKind,
    auto_archive_duration: Option(ThreadAutoArchiveDuration),
    invitable: Option(Bool),
    rate_limit_per_user: Option(Int),
  )
}

pub fn create_thread(name: String, type_: ThreadKind) -> CreateThread {
  CreateThread(
    name: name,
    type_: type_,
    auto_archive_duration: None,
    invitable: None,
    rate_limit_per_user: None,
  )
}

pub fn create_thread_body(payload: CreateThread) -> Body {
  body.json(
    wire.entries([
      #("name", Present(json.string(payload.name))),
      #("type", Present(json.int(thread_kind_int(payload.type_)))),
      #(
        "auto_archive_duration",
        archive(wire.opt(payload.auto_archive_duration)),
      ),
      #("invitable", wire.put(wire.opt(payload.invitable), json.bool)),
      #("rate_limit_per_user", seconds(wire.opt(payload.rate_limit_per_user))),
    ]),
  )
}

fn overwrites(value: Field(List(OverwriteBody))) -> Field(Json) {
  wire.put_list(value, overwrite_body_to_json)
}

fn archive(value: Field(ThreadAutoArchiveDuration)) -> Field(Json) {
  wire.put(value, auto_archive_duration_to_json)
}

fn seconds(value: Field(Int)) -> Field(Json) {
  wire.put(value, json.int)
}

fn quality(value: Field(VideoQualityMode)) -> Field(Json) {
  wire.put(value, video_quality_mode_to_json)
}

fn creatable_type_to_json(value: CreatableChannelType) -> Json {
  channel_type_to_json(case value {
    TextChannel -> GuildText
    VoiceChannel -> GuildVoice
    CategoryChannel -> GuildCategory
    AnnouncementChannel -> GuildAnnouncement
    StageChannel -> GuildStageVoice
    ForumChannel -> GuildForum
    MediaChannel -> GuildMedia
  })
}

fn conversion_to_json(value: ChannelConversion) -> Json {
  channel_type_to_json(case value {
    ToText -> GuildText
    ToAnnouncement -> GuildAnnouncement
  })
}

fn settable_flags_field(
  require_tag: Option(Bool),
  hide_media_download_options: Option(Bool),
) -> Field(Json) {
  case require_tag, hide_media_download_options {
    None, None -> Absent
    _, _ -> {
      let built = case require_tag == option.Some(True) {
        True -> with_flag(no_channel_flags, RequireTag)
        False -> no_channel_flags
      }
      let built = case hide_media_download_options == option.Some(True) {
        True -> with_flag(built, HideMediaDownloadOptions)
        False -> built
      }
      Present(flags.to_json(built))
    }
  }
}

fn pinned_to_json(pinned: Bool) -> Json {
  flags.to_json(case pinned {
    True -> channel_flags(of: [Pinned])
    False -> no_channel_flags
  })
}

pub fn get(
  api: api.Api,
  channel: id.ChannelId,
) -> Result(Channel, api.CallFailure) {
  api.execute(api, get_call(channel))
}

pub fn get_call(channel: id.ChannelId) -> Call(Channel) {
  rest.get([seg.lit("channels"), seg.channel(channel)], rest.Decoded(decoder()))
}

pub fn member_permissions(
  api: api.Api,
  channel: id.ChannelId,
  user: id.UserId,
  implicit implicit: Bool,
) -> Result(permissions.Effective, api.CallFailure) {
  api.execute(api, member_permissions_call(channel, user, implicit:))
}

pub fn member_permissions_call(
  channel: id.ChannelId,
  user: id.UserId,
  implicit implicit: Bool,
) -> Call(permissions.Effective) {
  permissions_call(channel, [seg.lit("member"), seg.id(user)], implicit)
}

pub fn role_permissions(
  api: api.Api,
  channel: id.ChannelId,
  role: id.RoleId,
  implicit implicit: Bool,
) -> Result(permissions.Effective, api.CallFailure) {
  api.execute(api, role_permissions_call(channel, role, implicit:))
}

pub fn role_permissions_call(
  channel: id.ChannelId,
  role: id.RoleId,
  implicit implicit: Bool,
) -> Call(permissions.Effective) {
  permissions_call(channel, [seg.lit("role"), seg.id(role)], implicit)
}

fn permissions_call(
  channel: id.ChannelId,
  whose: List(seg.Seg),
  implicit: Bool,
) -> Call(permissions.Effective) {
  rest.get(
    [seg.lit("channels"), seg.channel(channel), seg.lit("permissions"), ..whose],
    rest.Decoded(permissions.computed_decoder()),
  )
  |> rest.query(query.one("implicit", implicit, query.flag))
}

pub fn edit(
  api: api.Api,
  channel: id.ChannelId,
  edit: EditGuildChannel,
) -> Result(Channel, api.CallFailure) {
  api.execute(api, edit_call(channel, edit))
}

pub fn edit_call(
  channel: id.ChannelId,
  edit: EditGuildChannel,
) -> Call(Channel) {
  let call =
    rest.patch(
      [seg.lit("channels"), seg.channel(channel)],
      edit_guild_channel_body(edit),
      rest.Decoded(decoder()),
    )

  case edits_name_or_topic(edit) {
    True -> rest.split_bucket(call, "name-or-topic")
    False -> call
  }
}

pub fn edit_thread(
  api: api.Api,
  thread: id.ChannelId,
  edit: EditThread,
) -> Result(Channel, api.CallFailure) {
  api.execute(api, edit_thread_call(thread, edit))
}

pub fn edit_thread_call(
  thread: id.ChannelId,
  edit: EditThread,
) -> Call(Channel) {
  let call =
    rest.patch(
      [seg.lit("channels"), seg.channel(thread)],
      edit_thread_body(edit),
      rest.Decoded(decoder()),
    )

  case edit.name {
    None -> call
    _ -> rest.split_bucket(call, "name-or-topic")
  }
}

pub fn delete(
  api: api.Api,
  channel: id.ChannelId,
) -> Result(Channel, api.CallFailure) {
  api.execute(api, delete_call(channel))
}

pub fn delete_call(channel: id.ChannelId) -> Call(Channel) {
  rest.delete(
    [seg.lit("channels"), seg.channel(channel)],
    rest.Decoded(decoder()),
  )
}

pub fn open_dm(
  api: api.Api,
  recipient: id.UserId,
) -> Result(Channel, api.CallFailure) {
  api.execute(api, open_dm_call(recipient))
}

pub fn open_dm_call(recipient: id.UserId) -> Call(Channel) {
  rest.post(
    [seg.lit("users"), seg.lit("@me"), seg.lit("channels")],
    body.json([#("recipient_id", id.to_json(recipient))]),
    rest.Decoded(decoder()),
  )
}

pub fn typing(
  api: api.Api,
  channel: id.ChannelId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, typing_call(channel))
}

pub fn typing_call(channel: id.ChannelId) -> Call(Nil) {
  rest.post(
    [seg.lit("channels"), seg.channel(channel), seg.lit("typing")],
    body.NoBody,
    rest.NoContent(Nil),
  )
}

pub fn set_permission(
  api: api.Api,
  channel: id.ChannelId,
  overwrite: OverwriteBody,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, set_permission_call(channel, overwrite))
}

pub fn set_permission_call(
  channel: id.ChannelId,
  overwrite: OverwriteBody,
) -> Call(Nil) {
  rest.put(
    overwrite_at(channel, overwrite_id(overwrite)),
    overwrite_permissions_body(overwrite),
    rest.NoContent(Nil),
  )
}

pub fn clear_permission(
  api: api.Api,
  channel: id.ChannelId,
  overwrite: id.OverwriteId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, clear_permission_call(channel, overwrite))
}

pub fn clear_permission_call(
  channel: id.ChannelId,
  overwrite: id.OverwriteId,
) -> Call(Nil) {
  rest.delete(overwrite_at(channel, overwrite), rest.NoContent(Nil))
}

pub fn start_thread_from_message(
  api: api.Api,
  channel: id.ChannelId,
  message: id.MessageId,
  thread: CreateThreadFromMessage,
) -> Result(Channel, api.CallFailure) {
  api.execute(api, start_thread_from_message_call(channel, message, thread))
}

pub fn start_thread_from_message_call(
  channel: id.ChannelId,
  message: id.MessageId,
  thread: CreateThreadFromMessage,
) -> Call(Channel) {
  rest.post(
    [
      seg.lit("channels"),
      seg.channel(channel),
      seg.lit("messages"),
      seg.id(message),
      seg.lit("threads"),
    ],
    create_thread_from_message_body(thread),
    rest.Decoded(decoder()),
  )
}

pub fn start_thread(
  api: api.Api,
  channel: id.ChannelId,
  thread: CreateThread,
) -> Result(Channel, api.CallFailure) {
  api.execute(api, start_thread_call(channel, thread))
}

pub fn start_thread_call(
  channel: id.ChannelId,
  thread: CreateThread,
) -> Call(Channel) {
  rest.post(
    [seg.lit("channels"), seg.channel(channel), seg.lit("threads")],
    create_thread_body(thread),
    rest.Decoded(decoder()),
  )
}

pub fn join_thread(
  api: api.Api,
  thread: id.ChannelId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, join_thread_call(thread))
}

pub fn join_thread_call(thread: id.ChannelId) -> Call(Nil) {
  rest.put(
    thread_member_at(thread, seg.lit("@me")),
    body.NoBody,
    rest.NoContent(Nil),
  )
}

pub fn leave_thread(
  api: api.Api,
  thread: id.ChannelId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, leave_thread_call(thread))
}

pub fn leave_thread_call(thread: id.ChannelId) -> Call(Nil) {
  rest.delete(thread_member_at(thread, seg.lit("@me")), rest.NoContent(Nil))
}

pub fn add_thread_member(
  api: api.Api,
  thread: id.ChannelId,
  user: id.UserId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, add_thread_member_call(thread, user))
}

pub fn add_thread_member_call(
  thread: id.ChannelId,
  user: id.UserId,
) -> Call(Nil) {
  rest.put(
    thread_member_at(thread, seg.id(user)),
    body.NoBody,
    rest.NoContent(Nil),
  )
}

pub fn remove_thread_member(
  api: api.Api,
  thread: id.ChannelId,
  user: id.UserId,
) -> Result(Nil, api.CallFailure) {
  api.execute(api, remove_thread_member_call(thread, user))
}

pub fn remove_thread_member_call(
  thread: id.ChannelId,
  user: id.UserId,
) -> Call(Nil) {
  rest.delete(thread_member_at(thread, seg.id(user)), rest.NoContent(Nil))
}

pub fn public_archived_threads(
  api: api.Api,
  channel: id.ChannelId,
  before before: Option(TimeCursor),
  limit limit: Option(Int),
) -> Result(ThreadList, api.CallFailure) {
  api.execute(api, public_archived_threads_call(channel, before:, limit:))
}

pub fn public_archived_threads_call(
  channel: id.ChannelId,
  before before: Option(TimeCursor),
  limit limit: Option(Int),
) -> Call(ThreadList) {
  archived_threads(channel, "public", before, limit)
}

pub fn private_archived_threads(
  api: api.Api,
  channel: id.ChannelId,
  before before: Option(TimeCursor),
  limit limit: Option(Int),
) -> Result(ThreadList, api.CallFailure) {
  api.execute(api, private_archived_threads_call(channel, before:, limit:))
}

pub fn private_archived_threads_call(
  channel: id.ChannelId,
  before before: Option(TimeCursor),
  limit limit: Option(Int),
) -> Call(ThreadList) {
  archived_threads(channel, "private", before, limit)
}

fn archived_threads(
  channel: id.ChannelId,
  visibility: String,
  before: Option(TimeCursor),
  limit: Option(Int),
) -> Call(ThreadList) {
  rest.get(
    [
      seg.lit("channels"),
      seg.channel(channel),
      seg.lit("threads"),
      seg.lit("archived"),
      seg.lit(visibility),
    ],
    rest.Decoded(thread_list_decoder()),
  )
  |> rest.query(
    list.flatten([
      query.opt("before", before, time_cursor_value),
      query.opt("limit", limit, query.number),
    ]),
  )
}

fn thread_member_at(thread: id.ChannelId, who: seg.Seg) -> List(seg.Seg) {
  [seg.lit("channels"), seg.channel(thread), seg.lit("thread-members"), who]
}

fn overwrite_at(
  channel: id.ChannelId,
  overwrite: id.OverwriteId,
) -> List(seg.Seg) {
  [
    seg.lit("channels"),
    seg.channel(channel),
    seg.lit("permissions"),
    seg.id(overwrite),
  ]
}
