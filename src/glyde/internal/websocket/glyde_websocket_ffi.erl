-module(glyde_websocket_ffi).

-export([connect/4, send/2, recv/2, recv_or_wake/2, wake/1, close/1]).

connect(Host, Port, Options, Timeout) ->
    try ssl:connect(Host, Port, Options, Timeout) of
        {ok, Socket} ->
            {ok, Socket};
        {error, Reason} ->
            {error, trouble(Reason)}
    catch
        Class:Reason:Stack ->
            {error, raised(Class, Reason, Stack)}
    end.

send(Socket, Data) ->
    try ssl:send(Socket, Data) of
        ok ->
            {ok, nil};
        {error, Reason} ->
            {error, trouble(Reason)}
    catch
        Class:Reason:Stack ->
            {error, raised(Class, Reason, Stack)}
    end.

recv(Socket, Timeout) ->
    try ssl:recv(Socket, 0, Timeout) of
        {ok, Data} ->
            {ok, Data};
        {error, Reason} ->
            {error, trouble(Reason)}
    catch
        Class:Reason:Stack ->
            {error, raised(Class, Reason, Stack)}
    end.

recv_or_wake(Socket, 0) ->
    recv(Socket, 0);
recv_or_wake(Socket, Timeout) ->
    try ssl:setopts(Socket, [{active, once}]) of
        ok ->
            receive
                {ssl, Socket, Data} ->
                    {ok, Data};
                {ssl_closed, Socket} ->
                    {error, hangup};
                {ssl_error, Socket, Reason} ->
                    {error, trouble(Reason)};
                {glyde_wake} ->
                    passive(Socket)
            after Timeout ->
                passive(Socket)
            end;
        {error, Reason} ->
            {error, trouble(Reason)}
    catch
        Class:Reason:Stack ->
            {error, raised(Class, Reason, Stack)}
    end.

passive(Socket) ->
    case ssl:setopts(Socket, [{active, false}]) of
        ok ->
            receive
                {ssl, Socket, Data} -> {ok, Data};
                {ssl_closed, Socket} -> {error, hangup};
                {ssl_error, Socket, Reason} -> {error, trouble(Reason)}
            after 0 ->
                {error, stalled}
            end;
        {error, Reason} ->
            {error, trouble(Reason)}
    end.

wake(Pid) ->
    Pid ! {glyde_wake},
    nil.

close(Socket) ->
    try ssl:close(Socket) of
        _ ->
            nil
    catch
        _:_ ->
            nil
    end.

trouble(closed) ->
    hangup;
trouble(timeout) ->
    stalled;
trouble(Reason) ->
    {broken, glyde_term_ffi:describe(Reason)}.

raised(Class, Reason, Stack) ->
    {raised, glyde_term_ffi:describe(Class, Reason, Stack)}.
