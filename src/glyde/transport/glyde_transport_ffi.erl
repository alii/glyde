-module(glyde_transport_ffi).

-export([rescue/1]).

rescue(Attempt) ->
    try Attempt() of
        Result -> {ok, Result}
    catch
        Class:Reason:Stack -> {error, glyde_term_ffi:describe(Class, Reason, Stack)}
    end.
