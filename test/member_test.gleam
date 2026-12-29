import gleam/json
import gleam/list
import gleam/option.{None, Some}
import glyde/field.{Absent, Null, Present}
import glyde/flags
import glyde/id
import glyde/member
import glyde/permissions
import glyde/rest/body
import glyde/rest/image

fn parse(text: String) -> Result(member.GuildMember, json.DecodeError) {
  json.parse(text, member.decoder())
}

pub fn decodes_a_rest_member_test() {
  let assert Ok(who) =
    parse(
      "{\"user\":{\"id\":\"80351110224678912\",\"username\":\"nelly\"},\"nick\":\"NOT NELLY\",\"avatar\":\"ffff\",\"banner\":null,\"roles\":[\"41771983423143936\"],\"joined_at\":\"2015-04-26T06:26:56.936000+00:00\",\"premium_since\":null,\"deaf\":false,\"mute\":true,\"flags\":0,\"pending\":false}",
    )
  let assert Some(account) = who.user
  assert account.username == "nelly"
  assert who.nick == Some("NOT NELLY")
  assert who.avatar == Some("ffff")
  assert who.banner == None
  assert list.map(who.roles, id.to_string) == ["41771983423143936"]
  assert who.joined_at == Present("2015-04-26T06:26:56.936000+00:00")
  assert who.deaf == Some(False)
  assert who.mute == Some(True)
  assert who.pending == Some(False)
  assert who.permissions == None
}

pub fn decodes_an_interaction_resolved_member_test() {
  let assert Ok(who) =
    parse(
      "{\"nick\":null,\"roles\":[],\"joined_at\":\"2021-01-01T00:00:00.000000+00:00\",\"premium_since\":null,\"flags\":0,\"pending\":false,\"permissions\":\"104324673\"}",
    )
  assert who.user == None
  assert who.deaf == None
  assert who.mute == None
  let assert Some(perms) = who.permissions
  assert permissions.to_string(permissions.raw(perms)) == "104324673"
  assert permissions.allows(perms, permissions.ViewChannel) == True
}

pub fn decodes_a_guild_member_update_test() {
  let assert Ok(who) =
    parse(
      "{\"user\":{\"id\":\"1\"},\"roles\":[\"2\"],\"joined_at\":\"2021-01-01T00:00:00+00:00\",\"nick\":null,\"pending\":false}",
    )
  assert who.flags == None
  assert who.deaf == None
  assert who.mute == None

  let assert Ok(cleared) =
    parse("{\"user\":{\"id\":\"1\"},\"roles\":[\"2\"],\"flags\":0}")
  assert cleared.flags == Some(member.no_member_flags)
}

pub fn a_guest_has_no_join_date_test() {
  let assert Ok(guest) = parse("{\"roles\":[],\"joined_at\":null}")
  assert guest.joined_at == Null

  let assert Ok(partial) = parse("{\"roles\":[]}")
  assert partial.joined_at == Absent
}

pub fn roles_tolerates_absent_and_null_test() {
  let cases = ["{}", "{\"roles\":null}", "{\"roles\":[]}"]
  list.each(cases, fn(text) {
    let assert Ok(who) = parse(text)
    assert who.roles == []
  })
}

pub fn pending_stays_unknown_when_absent_test() {
  let assert Ok(quiet) = parse("{\"roles\":[]}")
  assert quiet.pending == None

  let assert Ok(loud) = parse("{\"roles\":[],\"pending\":true}")
  assert loud.pending == Some(True)
}

pub fn member_flag_bits_test() {
  let table = [
    #(member.DidRejoin, 1),
    #(member.CompletedOnboarding, 2),
    #(member.BypassesVerification, 4),
    #(member.StartedOnboarding, 8),
    #(member.IsGuest, 16),
    #(member.StartedHomeActions, 32),
    #(member.CompletedHomeActions, 64),
    #(member.AutomodQuarantinedUsername, 128),
    #(member.DmSettingsUpsellAcknowledged, 512),
    #(member.AutomodQuarantinedGuildTag, 1024),
  ]
  list.each(table, fn(row) {
    let #(flag, bit) = row
    assert member.has_flag(flags.from_int(bit), flag) == True
    assert member.has_flag(flags.from_int(0), flag) == False
  })
}

pub fn bit_256_belongs_to_no_named_flag_test() {
  let flags = flags.from_int(256)
  let named = [
    member.DidRejoin,
    member.CompletedOnboarding,
    member.BypassesVerification,
    member.StartedOnboarding,
    member.IsGuest,
    member.StartedHomeActions,
    member.CompletedHomeActions,
    member.AutomodQuarantinedUsername,
    member.DmSettingsUpsellAcknowledged,
    member.AutomodQuarantinedGuildTag,
  ]
  list.each(named, fn(flag) {
    assert member.has_flag(flags, flag) == False
  })
  assert flags.to_int(flags) == 256
}

pub fn unknown_flag_bits_survive_test() {
  let assert Ok(who) = parse("{\"roles\":[],\"flags\":2097153}")
  let assert Some(flags) = who.flags
  assert flags.to_int(flags) == 2_097_153
  assert member.has_flag(flags, member.DidRejoin) == True
}

pub fn member_flags_are_buildable_test() {
  let both =
    member.member_flags(of: [member.DidRejoin, member.BypassesVerification])
  assert flags.to_int(both) == 5
  assert flags.to_int(member.member_flags(of: [])) == 0

  let dropped = member.without_flag(both, member.DidRejoin)
  assert flags.to_int(dropped) == 4
  assert member.without_flag(dropped, member.DidRejoin) == dropped

  let added = member.with_flag(dropped, member.IsGuest)
  assert flags.to_int(added) == 20
  assert member.with_flag(added, member.IsGuest) == added
}

pub fn display_name_prefers_the_nickname_test() {
  let table = [
    #(
      "{\"roles\":[],\"nick\":\"Nick\",\"user\":{\"id\":\"1\",\"username\":\"name\",\"global_name\":\"Global\"}}",
      Some("Nick"),
    ),
    #(
      "{\"roles\":[],\"nick\":null,\"user\":{\"id\":\"1\",\"username\":\"name\",\"global_name\":\"Global\"}}",
      Some("Global"),
    ),
    #(
      "{\"roles\":[],\"user\":{\"id\":\"1\",\"username\":\"name\",\"global_name\":null}}",
      Some("name"),
    ),
    #("{\"roles\":[]}", None),
    #("{\"roles\":[],\"user\":{\"id\":\"1\"}}", None),
  ]
  list.each(table, fn(row) {
    let #(text, expected) = row
    let assert Ok(who) = parse(text)
    assert member.display_name(who) == expected
  })
}

pub fn a_malformed_permission_field_fails_test() {
  let assert Error(_) = parse("{\"roles\":[],\"permissions\":\"not a number\"}")
  let assert Error(_) = parse("{\"roles\":[],\"permissions\":104324673}")
}

pub fn a_timeout_expiry_is_the_string_discord_sent_test() {
  let assert Ok(muted) =
    parse(
      "{\"roles\":[],\"communication_disabled_until\":\"2099-01-01T00:00:00+00:00\"}",
    )
  assert muted.communication_disabled_until == Some("2099-01-01T00:00:00+00:00")

  let assert Ok(free) =
    parse("{\"roles\":[],\"communication_disabled_until\":null}")
  assert free.communication_disabled_until == None
}

fn payload_json(sent: body.Body) -> String {
  let assert body.Form(payload:, files: _) = sent
  json.to_string(json.object(payload))
}

fn edited(value: member.EditGuildMember) -> String {
  payload_json(member.edit_guild_member_body(value))
}

pub fn an_empty_member_edit_says_nothing_test() {
  assert edited(member.edit_guild_member()) == "{}"
}

pub fn the_three_clearing_fields_test() {
  let base = member.edit_guild_member()

  let cases = [
    #(member.EditGuildMember(..base, nick: Null), "{\"nick\":null}"),
    #(member.EditGuildMember(..base, channel_id: Null), "{\"channel_id\":null}"),
    #(
      member.EditGuildMember(..base, communication_disabled_until: Null),
      "{\"communication_disabled_until\":null}",
    ),
  ]

  list.each(cases, fn(row) {
    let #(body, expected) = row
    assert edited(body) == expected
  })
}

pub fn setting_the_same_three_fields_test() {
  let body =
    member.EditGuildMember(
      ..member.edit_guild_member(),
      nick: Present("Mod"),
      channel_id: Present(id.from_string("9")),
      communication_disabled_until: Present("2024-01-01T00:00:00.000Z"),
    )

  assert edited(body)
    == "{\"nick\":\"Mod\",\"channel_id\":\"9\","
    <> "\"communication_disabled_until\":\"2024-01-01T00:00:00.000Z\"}"
}

pub fn roles_replace_the_whole_set_test() {
  let base = member.edit_guild_member()

  assert edited(
      member.EditGuildMember(
        ..base,
        roles: Some([id.from_string("1"), id.from_string("2")]),
      ),
    )
    == "{\"roles\":[\"1\",\"2\"]}"

  assert edited(member.EditGuildMember(..base, roles: Some([])))
    == "{\"roles\":[]}"

  assert edited(member.EditGuildMember(..base, roles: None)) == "{}"
}

pub fn voice_state_is_two_plain_booleans_test() {
  let body =
    member.EditGuildMember(
      ..member.edit_guild_member(),
      mute: Some(True),
      deaf: Some(False),
    )

  assert edited(body) == "{\"mute\":true,\"deaf\":false}"
}

pub fn the_bypass_flag_is_the_whole_flags_field_test() {
  let base = member.edit_guild_member()

  assert edited(
      member.EditGuildMember(..base, bypasses_verification: Some(True)),
    )
    == "{\"flags\":4}"

  assert edited(
      member.EditGuildMember(..base, bypasses_verification: Some(False)),
    )
    == "{\"flags\":0}"

  assert edited(member.EditGuildMember(..base, bypasses_verification: None))
    == "{}"
}

pub fn an_absent_field_is_never_written_test() {
  let body = member.EditGuildMember(..member.edit_guild_member(), nick: Absent)

  assert edited(body) == "{}"
}

pub fn an_empty_current_member_edit_says_nothing_test() {
  assert payload_json(
      member.edit_current_member_body(member.edit_current_member()),
    )
    == "{}"
}

pub fn the_current_member_can_clear_all_four_test() {
  let body =
    member.EditCurrentMember(nick: Null, avatar: Null, banner: Null, bio: Null)

  assert payload_json(member.edit_current_member_body(body))
    == "{\"nick\":null,\"avatar\":null,\"banner\":null,\"bio\":null}"
}

pub fn an_avatar_is_a_data_uri_test() {
  let assert Ok(avatar) =
    image.from_bytes(<<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A>>)
  let assert Ok(banner) =
    image.from_bytes(<<0x47, 0x49, 0x46, 0x38, 0x39, 0x61>>)

  let body =
    member.EditCurrentMember(
      ..member.edit_current_member(),
      avatar: Present(avatar),
      banner: Present(banner),
    )

  assert payload_json(member.edit_current_member_body(body))
    == "{\"avatar\":\"data:image/png;base64,iVBORw0KGgo=\","
    <> "\"banner\":\"data:image/gif;base64,R0lGODlh\"}"
}

pub fn every_payload_reaches_its_endpoint_test() {
  let edit =
    member.EditGuildMember(..member.edit_guild_member(), nick: Present("Mod"))
  assert member.edit_guild_member_body(edit)
    == body.json([#("nick", json.string("Mod"))])

  let current =
    member.EditCurrentMember(..member.edit_current_member(), bio: Null)
  assert member.edit_current_member_body(current)
    == body.json([#("bio", json.null())])
}
