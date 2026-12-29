import gleam/bool
import gleam/int
import gleam/json
import gleam/option.{type Option}
import glyde/field.{Present}
import glyde/gateway/frame.{type Outbound, SendIdentify, outbound}
import glyde/gateway/presence.{type Presence}
import glyde/intents.{type Intents}
import glyde/token
import glyde/wire

const min_large_threshold: Int = 50

const max_large_threshold: Int = 250

pub opaque type Sharding {
  Sharding(index: Int, count: Int)
}

pub type ShardingError {
  EmptyFleet(count: Int)
  IndexOutOfRange(index: Int, count: Int)
}

pub fn sharding(
  index index: Int,
  count count: Int,
) -> Result(Sharding, ShardingError) {
  use <- bool.guard(when: count < 1, return: Error(EmptyFleet(count:)))
  use <- bool.guard(
    when: index < 0 || index >= count,
    return: Error(IndexOutOfRange(index:, count:)),
  )
  Ok(Sharding(index:, count:))
}

pub fn unsharded() -> Sharding {
  Sharding(index: 0, count: 1)
}

pub fn shard_index(sharding: Sharding) -> Int {
  sharding.index
}

pub fn shard_count(sharding: Sharding) -> Int {
  sharding.count
}

pub opaque type LargeThreshold {
  LargeThreshold(value: Int)
}

pub fn large_threshold(value: Int) -> LargeThreshold {
  LargeThreshold(int.clamp(
    value,
    min: min_large_threshold,
    max: max_large_threshold,
  ))
}

pub fn large_threshold_value(threshold: LargeThreshold) -> Int {
  threshold.value
}

pub type Properties {
  Properties(os: String, browser: String, device: String)
}

pub type Identity {
  Identity(
    token: token.Token,
    intents: Intents,
    properties: Properties,
    large_threshold: LargeThreshold,
    shard: Sharding,
    presence: Option(Presence),
  )
}

pub fn identify(identity: Identity) -> Outbound {
  let data =
    wire.object([
      #("token", Present(json.string(token.reveal(identity.token)))),
      #(
        "properties",
        Present(
          json.object([
            #("os", json.string(identity.properties.os)),
            #("browser", json.string(identity.properties.browser)),
            #("device", json.string(identity.properties.device)),
          ]),
        ),
      ),
      #("compress", Present(json.bool(False))),
      #(
        "large_threshold",
        Present(json.int(large_threshold_value(identity.large_threshold))),
      ),
      #(
        "shard",
        Present(
          json.preprocessed_array([
            json.int(identity.shard.index),
            json.int(identity.shard.count),
          ]),
        ),
      ),
      #("intents", Present(intents.to_json(identity.intents))),
      #("presence", wire.put(wire.opt(identity.presence), presence.to_json)),
    ])
  outbound(SendIdentify, data)
}
