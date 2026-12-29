import gleam/bit_array
import gleam/dynamic/decode.{type Decoder}
import gleam/int
import gleam/json.{type Json}
import gleam/order.{type Order}
import gleam/result
import gleam/string

pub opaque type Id(kind) {
  Id(text: String)
}

pub type Application

pub type Attachment

pub type Channel

pub type Command

pub type Emoji

pub type Integration

pub type Guild

pub type Interaction

pub type Message

pub type Overwrite

pub type Role

pub type ScheduledEvent

pub type Sku

pub type Sticker

pub type SubscriptionListing

pub type User

pub type Webhook

pub type ApplicationId =
  Id(Application)

pub type AttachmentId =
  Id(Attachment)

pub type ChannelId =
  Id(Channel)

pub type CommandId =
  Id(Command)

pub type EmojiId =
  Id(Emoji)

pub type GuildId =
  Id(Guild)

pub type IntegrationId =
  Id(Integration)

pub type InteractionId =
  Id(Interaction)

pub type MessageId =
  Id(Message)

pub type OverwriteId =
  Id(Overwrite)

pub type RoleId =
  Id(Role)

pub type ScheduledEventId =
  Id(ScheduledEvent)

pub type SkuId =
  Id(Sku)

pub type StickerId =
  Id(Sticker)

pub type SubscriptionListingId =
  Id(SubscriptionListing)

pub type UserId =
  Id(User)

pub type WebhookId =
  Id(Webhook)

pub opaque type Tag(kind) {
  Tag
}

pub const application: Tag(Application) = Tag

pub const attachment: Tag(Attachment) = Tag

pub const channel: Tag(Channel) = Tag

pub const command: Tag(Command) = Tag

pub const emoji: Tag(Emoji) = Tag

pub const guild: Tag(Guild) = Tag

pub const integration: Tag(Integration) = Tag

pub const interaction: Tag(Interaction) = Tag

pub const message: Tag(Message) = Tag

pub const overwrite: Tag(Overwrite) = Tag

pub const role: Tag(Role) = Tag

pub const scheduled_event: Tag(ScheduledEvent) = Tag

pub const sku: Tag(Sku) = Tag

pub const sticker: Tag(Sticker) = Tag

pub const subscription_listing: Tag(SubscriptionListing) = Tag

pub const user: Tag(User) = Tag

pub const webhook: Tag(Webhook) = Tag

pub fn from_string(text: String) -> Id(kind) {
  Id(text)
}

pub fn retag(id: Id(a), to _tag: Tag(b)) -> Id(b) {
  Id(id.text)
}

pub fn parse(text: String) -> Result(Id(kind), Nil) {
  case text {
    "0" -> Ok(Id(text))
    "0" <> _ -> Error(Nil)
    _ ->
      case is_digits(text), int.parse(text) {
        True, Ok(snowflake) if snowflake <= max_snowflake -> Ok(Id(text))
        _, _ -> Error(Nil)
      }
  }
}

pub fn plausible(text: String) -> Bool {
  let bytes = <<text:utf8>>
  let size = bit_array.byte_size(bytes)
  size >= 17 && size <= 19 && all_digits(bytes)
}

const max_digits: Int = 20

fn is_digits(text: String) -> Bool {
  let bytes = <<text:utf8>>
  let size = bit_array.byte_size(bytes)
  size >= 1 && size <= max_digits && all_digits(bytes)
}

fn all_digits(bytes: BitArray) -> Bool {
  case bytes {
    <<>> -> True
    <<c, rest:bytes>> if c >= 0x30 && c <= 0x39 -> all_digits(rest)
    _ -> False
  }
}

pub fn compare(a: Id(kind), b: Id(kind)) -> Order {
  let la = string.length(a.text)
  let lb = string.length(b.text)
  case int.compare(la, lb) {
    order.Eq -> string.compare(a.text, b.text)
    other -> other
  }
}

const timestamp_shift: Int = 22

const max_snowflake: Int = 18_446_744_073_709_551_615

pub fn created_at_ms(id: Id(kind)) -> Result(Int, Nil) {
  case id.text, int.parse(id.text) {
    "+" <> _, _ | "-" <> _, _ -> Error(Nil)
    _, Ok(snowflake) if snowflake <= max_snowflake ->
      Ok(int.bitwise_shift_right(snowflake, timestamp_shift) + discord_epoch_ms)
    _, _ -> Error(Nil)
  }
}

pub fn created_at_ms_or(id: Id(kind), default default: Int) -> Int {
  created_at_ms(id) |> result.unwrap(default)
}

pub const discord_epoch_ms: Int = 1_420_070_400_000

pub fn to_string(id: Id(kind)) -> String {
  id.text
}

pub fn to_json(id: Id(kind)) -> Json {
  json.string(id.text)
}

pub fn decoder() -> Decoder(Id(kind)) {
  use text <- decode.then(decode.string)
  case is_digits(text) {
    True -> decode.success(Id(text))
    False -> decode.failure(Id(""), "Snowflake")
  }
}

pub fn lenient_decoder() -> Decoder(Id(kind)) {
  decode.one_of(decoder(), or: [
    decode.then(decode.int, fn(n) {
      case n >= 0 && n <= max_snowflake {
        True -> decode.success(Id(int.to_string(n)))
        False -> decode.failure(Id(""), "Snowflake")
      }
    }),
  ])
}
