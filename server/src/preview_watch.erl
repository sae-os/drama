-module(preview_watch).
-include_lib("kernel/include/file.hrl").
-export([snapshot/1, build/2, publish/1, websocket/1]).

% Inspect configured source and theme roots. Byte hashes detect
% same-size saves even on filesystems with one-second timestamps.
snapshot({Source, <<>>}) ->
    {scan(<<"book.toml">>), scan(Source)};
snapshot({Source, Theme}) ->
    {scan(<<"book.toml">>), scan(Source), scan(Theme)}.

scan(Path) ->
    case file:read_link_info(Path) of
        {ok, #file_info{type = directory}} ->
            case file:list_dir_all(Path) of
                {ok, Names} ->
                    [{Name, scan(filename:join(Path, Name))} || Name <- lists:sort(Names)];
                Error -> Error
            end;
        {ok, #file_info{type = regular}} ->
            case file:read_file(Path) of
                {ok, Bytes} -> crypto:hash(sha256, Bytes);
                Error -> Error
            end;
        {ok, Info} -> Info#file_info.type;
        Error -> Error
    end.

% The executable path and arguments never pass through a shell. Ada emits
% validated paths before rendering, so a broken new chapter can be repaired.
build(Executable, Source) ->
    Port = open_port({spawn_executable, Executable}, [
        binary, exit_status, use_stdio, {args, ["build"]},
        {env, [{"DRAMA_PREVIEW_PATHS", "1"}]}]),
    collect(Port, Source, <<>>).

collect(Port, Source, Acc) ->
    receive
        {Port, {data, Bytes}} -> collect(Port, Source, <<Acc/binary, Bytes/binary>>);
        {Port, {exit_status, Status}} ->
            case binary:split(Acc, <<"\n">>, [global]) of
                [Src, Root, Theme, <<>>] when Status =:= 0 -> {published, {Src, Theme}, Root};
                [Src, _, Theme, <<>>] -> {failed, {Src, Theme}};
                _ -> {failed, Source}
            end
    end.

publish(Root) ->
    persistent_term:put(drama_output, Root),
    [Pid ! reload || Pid <- pg:get_members(drama_readers)],
    nil.

websocket({Socket, _, _, H}) ->
    Host = maps:get(<<"host">>, H),
    Key = maps:get(<<"sec-websocket-key">>, H, <<>>),
    Origin = maps:get(<<"origin">>, H, <<>>),
    Valid = string:lowercase(maps:get(<<"upgrade">>, H, <<>>)) =:= <<"websocket">>
        andalso maps:get(<<"sec-websocket-version">>, H, <<>>) =:= <<"13">>
        andalso Origin =:= <<"http://", Host/binary>>
        andalso byte_size(Key) =:= 24,
    case Valid of
        false -> gen_tcp:send(Socket, "HTTP/1.1 400 Bad Request\r\nConnection: close\r\n\r\n");
        true ->
            Accept = base64:encode(crypto:hash(sha,
                <<Key/binary, "258EAFA5-E914-47DA-95CA-C5AB0DC85B11">>)),
            ok = inet:setopts(Socket, [{packet, raw}, {active, once}]),
            ok = pg:join(drama_readers, self()),
            ok = gen_tcp:send(Socket, ["HTTP/1.1 101 Switching Protocols\r\n",
                "Upgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ",
                Accept, "\r\n\r\n"]),
            wait(Socket)
    end,
    nil.

% The preview channel is one-way. Browser disconnects clean up membership.
wait(Socket) ->
    receive
        reload ->
            case gen_tcp:send(Socket, <<16#81, 6, "reload">>) of
                ok -> wait(Socket);
                _ -> ok
            end;
        {tcp, Socket, _} -> gen_tcp:send(Socket, <<16#88, 0>>);
        {tcp_closed, Socket} -> ok;
        {tcp_error, Socket, _} -> ok
    end.
