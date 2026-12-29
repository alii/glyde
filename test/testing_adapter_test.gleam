import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import glyde/client
import glyde/gateway
import glyde/gateway/close
import glyde/gateway/frame
import glyde/testing/adapter

pub fn client_conforms_test() {
  let failures =
    adapter.run_all(adapter.over_client())
    |> list.filter(adapter.failed)
    |> list.map(adapter.describe)

  assert failures == []
}

pub fn every_scenario_ran_test() {
  let names = list.map(adapter.scenarios(), fn(scenario) { scenario.name })

  assert names
    == [
      "self-close echo",
      "handler re-enters",
      "lost ArmTimer",
      "stale fire",
      "peer close resumes",
    ]
}

pub fn fabricated_conn_is_caught_test() {
  let broken =
    adapter.Adapter(..adapter.over_client(), feed: fn(bot, input) {
      case input {
        gateway.Closed(_, code) -> client.closed(bot, client.conn(bot), code)
        _ -> client.feed(bot, input)
      }
    })

  assert diverged(adapter.run(scenario("self-close echo"), broken))
}

pub fn dropped_zero_delay_arm_is_caught_test() {
  let broken =
    adapter.Adapter(..adapter.over_client(), start: fn(setup: adapter.Setup) {
      let honest = setup.transport
      adapter.over_client().start(
        adapter.Setup(
          ..setup,
          transport: client.Transport(..honest, arm: fn(world, timer, in_ms, s) {
            case in_ms {
              0 -> world
              _ -> honest.arm(world, timer, in_ms, s)
            }
          }),
        ),
      )
    })

  assert diverged(adapter.run(scenario("lost ArmTimer"), broken))
}

pub fn invented_stamp_is_caught_test() {
  let broken =
    adapter.Adapter(..adapter.over_client(), feed: fn(bot, input) {
      case input {
        gateway.Fired(timer, _) ->
          client.feed(bot, gateway.Fired(timer, current_stamp(bot, timer)))
        _ -> client.feed(bot, input)
      }
    })

  assert diverged(adapter.run(scenario("stale fire"), broken))
}

fn current_stamp(
  bot: client.Bot(adapter.World),
  timer: gateway.Timer,
) -> gateway.Stamp {
  let stamps = gateway.stamps(client.shard(bot))
  case timer {
    gateway.Heartbeat -> stamps.heartbeat
    gateway.Handshake -> stamps.handshake
    gateway.Reconnect -> stamps.reconnect
    gateway.Commands -> stamps.commands
  }
}

fn scenario(name: String) -> adapter.Scenario {
  let assert Ok(found) =
    list.find(adapter.scenarios(), fn(scenario) { scenario.name == name })
  found
}

fn diverged(report: adapter.Report) -> Bool {
  case report.verdict {
    adapter.Diverged(..) -> True
    _ -> False
  }
}

pub fn mis_ordered_beat_is_unplayable_test() {
  let lost_arm = scenario("lost ArmTimer")
  let mis_ordered = adapter.Scenario(..lost_arm, beats: [adapter.Connects])

  let report = adapter.run(mis_ordered, adapter.over_client())

  assert report.verdict
    == adapter.Unplayable(at: 0, beat: adapter.Connects, trace: [
      adapter.Disarmed(gateway.Heartbeat),
      adapter.Disarmed(gateway.Handshake),
      adapter.Disarmed(gateway.Commands),
      adapter.Armed(gateway.Reconnect, 0),
    ])
  assert report.scenario.expect == lost_arm.expect

  assert string.contains(adapter.describe(report), "  wanted 4: Dialled(")
}

pub fn silent_transport_is_not_the_script_s_fault_test() {
  let deaf =
    adapter.Adapter(..adapter.over_client(), start: fn(setup: adapter.Setup) {
      adapter.over_client().start(
        adapter.Setup(..setup, transport: client.discarding()),
      )
    })

  let report = adapter.run(scenario("self-close echo"), deaf)
  let text = adapter.describe(report)

  let assert adapter.Unplayable(at:, beat:, trace:) = report.verdict
  assert at == 1
  assert beat == adapter.Connects
  assert trace == []
  assert report.scenario.expect == scenario("self-close echo").expect
  assert string.contains(text, "  wanted 3: Armed(Reconnect, 0)")
  assert string.contains(text, "  wanted 4: Dialled(")
  assert !string.contains(text, "SCRIPT")
}

pub fn traces_carry_no_token_test() {
  let world =
    adapter.recorder().send(
      adapter.blank(),
      frame.outbound(
        frame.SendIdentify,
        json.object([#("token", json.string("x"))]),
      ),
    )

  assert adapter.acts(world) == [adapter.Wrote(adapter.SentIdentify)]
}

pub fn acts_are_named_by_the_frames_own_opcode_test() {
  let world =
    adapter.recorder().send(
      adapter.blank(),
      frame.outbound(frame.SendVoiceStateUpdate, json.null()),
    )

  assert adapter.acts(world) == [adapter.Wrote(adapter.SentOther(4))]
}

pub fn blank_world_is_empty_test() {
  let world = adapter.blank()

  assert adapter.acts(world) == []
  assert world.socket == None
  assert world.closing == None
}

pub fn reconnecting_records_its_delay_test() {
  let world =
    adapter.saw(
      adapter.blank(),
      gateway.Reconnecting(
        in_ms: 577,
        resuming: True,
        why: gateway.PeerClosed(Some(4000)),
      ),
    )

  assert adapter.acts(world) == [adapter.Reconnecting(577, True)]
}

pub fn halted_records_which_ending_it_was_test() {
  let assert Ok(fleet) = gateway.sharding(index: 0, count: 1)
  let refused = gateway.Fatal(reason: close.BadToken, shard: fleet)

  assert adapter.acts(adapter.saw(adapter.blank(), gateway.Halted(refused)))
    == [adapter.Halted(refused)]

  assert adapter.acts(adapter.saw(
      adapter.blank(),
      gateway.Halted(gateway.Requested),
    ))
    == [adapter.Halted(gateway.Requested)]
}
