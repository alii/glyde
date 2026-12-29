-module(glyde_runtime_ffi).

-export([post/2]).

post(Name, Message) ->
    case whereis(Name) of
        undefined ->
            {error, nil};
        Pid ->
            Pid ! {Name, Message},
            {ok, nil}
    end.
