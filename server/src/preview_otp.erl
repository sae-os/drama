-module(preview_otp).
-include_lib("kernel/include/file.hrl").
-export([listen/2, lookup/2, respond/4]).

listen(Handler, Watch) ->
    [Root, PortText, Executable, Source, Theme] = init:get_plain_arguments(),
    {ok, Listener} = gen_tcp:listen(list_to_integer(PortText), [
        binary, {ip, {127,0,0,1}}, {active, false}, {reuseaddr, true},
        {packet, http_bin}, {packet_size, 8192}, {send_timeout, 5000}]),
    {ok, Port} = inet:port(Listener),
    {ok, _} = pg:start_link(),
    persistent_term:put(drama_output, unicode:characters_to_binary(Root)),
    spawn_link(Watch(unicode:characters_to_binary(Executable),
                     {unicode:characters_to_binary(Source), unicode:characters_to_binary(Theme)})),
    io:format("DRAMA preview http://127.0.0.1:~B/~n", [Port]),
    accept(Listener, Handler, Port).

accept(Listener, Handler, Port) ->
    {ok, Socket} = gen_tcp:accept(Listener),
    Owner = spawn(fun() ->
        receive
            start ->
                try request(Socket, Handler, persistent_term:get(drama_output), Port)
                after gen_tcp:close(Socket) end
        after 5000 -> ok
        end
    end),
    ok = gen_tcp:controlling_process(Socket, Owner),
    Owner ! start,
    accept(Listener, Handler, Port).

headers(_, _, 0) -> invalid;
headers(Socket, Acc, Count) ->
    case gen_tcp:recv(Socket, 0, 5000) of
        {ok, http_eoh} -> Acc;
        {ok, {http_header, _, Key, _, Value}} ->
            Name = string:lowercase(iolist_to_binary(io_lib:format("~s", [Key]))),
            headers(Socket, Acc#{Name => Value}, Count - 1);
        _ -> invalid
    end.

request(Socket, Handler, Root, Port) ->
    case gen_tcp:recv(Socket, 0, 5000) of
        {ok, {http_request, Method, {abs_path, URL}, _}} ->
            H = headers(Socket, #{}, 64),
            P = integer_to_binary(Port),
            Hosts = [<<"127.0.0.1:", P/binary>>, <<"localhost:", P/binary>>],
            case is_map(H) andalso lists:member(maps:get(<<"host">>, H, <<>>), Hosts) of
                true ->
                    [Path | _] = binary:split(URL, <<"?">>),
                    Verb = case is_atom(Method) of
                        true -> atom_to_binary(Method);
                        false -> Method
                    end,
                    Handler({Socket, Root, Method, H}, Verb, Path);
                false -> bad_request(Socket)
            end;
        _ -> bad_request(Socket)
    end.

bad_request(Socket) ->
    respond({Socket, undefined, undefined, #{}}, 400, <<"text/plain">>, <<"Bad request">>).

respond({Socket, _, Method, _}, Status, Mime, Body) ->
    Reason = case Status of
        200 -> "OK"; 400 -> "Bad Request"; 403 -> "Forbidden";
        404 -> "Not Found"; 405 -> "Method Not Allowed"
    end,
    gen_tcp:send(Socket, ["HTTP/1.1 ", integer_to_list(Status), " ", Reason,
        "\r\nConnection: close\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff",
        "\r\nContent-Type: ", Mime, "\r\nContent-Length: ", integer_to_list(byte_size(Body)),
        "\r\n\r\n", case Method of 'HEAD' -> <<>>; _ -> Body end]),
    nil.

lookup({_, Root, _, _}, <<"/", Raw/binary>>) ->
    case uri_string:percent_decode(Raw) of
        Path when is_binary(Path) ->
            File = case Path of
                <<>> -> <<"index.html">>;
                _ -> case binary:last(Path) of
                    $/ -> <<Path/binary, "index.html">>;
                    _ -> Path
                end
            end,
            Parts = binary:split(File, <<"/">>, [global]),
            case lists:any(fun unsafe/1, Parts) of
                true -> forbidden;
                false -> read(Root, File, Parts)
            end;
        _ -> invalid
    end.

unsafe(<<>>) -> true;
unsafe(<<".", _/binary>>) -> true;
unsafe(Name) -> binary:match(Name, [<<"\\">>, <<0>>]) =/= nomatch.

% Check each component, including the configured output directory.
safe(_, []) -> true;
safe(Parent, [Name | Rest]) ->
    Path = filename:join(Parent, Name),
    case file:read_link_info(Path) of
        {ok, #file_info{type = directory}} -> safe(Path, Rest);
        {ok, #file_info{type = regular}} -> Rest =:= [];
        {error, enoent} -> true;
        _ -> false
    end.

read(Root, File, Parts) ->
    case safe(<<".">>, filename:split(Root) ++ Parts) of
        false -> forbidden;
        true ->
            case file:read_file(filename:join(Root, File)) of
                {ok, Data} -> {found, string:lowercase(filename:extension(File)), Data};
                _ -> missing
            end
    end.
