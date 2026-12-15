%% A real TLS socket over loopback, for the one read a script cannot stand in
%% for: `recv_or_wake`, which waits on the mailbox as well as on ssl.

-module(glyde_wake_test_ffi).

-export([woken_then_read/0]).

%% Starts a reader that would wait a minute, wakes it, then sends it bytes.
%% Gives back what the woken read said and what the read after it said.
woken_then_read() ->
    {ok, _} = application:ensure_all_started(ssl),
    Key = [{key, {namedCurve, secp256r1}}, {digest, sha256}],
    #{server_config := ServerConfig, client_config := ClientConfig} =
        public_key:pkix_test_data(#{
            server_chain => #{root => Key, intermediates => [], peer => Key},
            client_chain => #{root => Key, intermediates => [], peer => Key}
        }),
    {ok, Listen} = ssl:listen(0, [binary, {active, false} | ServerConfig]),
    {ok, {_, Port}} = ssl:sockname(Listen),
    Server = spawn_link(fun() ->
        {ok, Accepted} = ssl:transport_accept(Listen),
        {ok, Shaken} = ssl:handshake(Accepted),
        receive send_bytes -> ok = ssl:send(Shaken, <<"hello">>) end,
        receive stop -> ok end
    end),
    %% The test chain names no host, and the bytes are what this test is about.
    Unverified = [{verify, verify_none} | lists:keydelete(verify, 1, ClientConfig)],
    {ok, Client} = ssl:connect("localhost", Port, [binary, {active, false} | Unverified]),
    Parent = self(),
    Reader = spawn_link(fun() ->
        receive go -> ok end,
        Parent ! {first, glyde_websocket_ffi:recv_or_wake(Client, 60000)},
        Parent ! {second, glyde_websocket_ffi:recv_or_wake(Client, 60000)}
    end),
    ok = ssl:controlling_process(Client, Reader),
    Reader ! go,
    glyde_websocket_ffi:wake(Reader),
    First = receive {first, F} -> F after 5000 -> no_answer end,
    Server ! send_bytes,
    Second = receive {second, S} -> S after 5000 -> no_answer end,
    Server ! stop,
    ok = ssl:close(Listen),
    {First, Second}.
