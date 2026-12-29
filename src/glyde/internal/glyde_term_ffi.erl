-module(glyde_term_ffi).

-export([describe/1, describe/3]).

describe(Term) ->
    unicode:characters_to_binary(io_lib:format("~0p", [Term])).

describe(Class, Reason, [Frame | _]) ->
    unicode:characters_to_binary(
        io_lib:format("~s: ~0P at ~0p", [Class, Reason, 12, Frame])
    );
describe(Class, Reason, []) ->
    unicode:characters_to_binary(io_lib:format("~s: ~0P", [Class, Reason, 12])).
