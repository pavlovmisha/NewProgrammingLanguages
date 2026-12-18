%%%-------------------------------------------------------------------
%%% @doc Параллельный расчёт времени остывания тела.
%%% Модель Ньютона: T(t) = T_env + (T0 - T_env) * exp(-k * t).
%%% Время достижения T_target ищется бисекцией в отдельных процессах.
%%%-------------------------------------------------------------------
-module(cooling).
-export([main/1, compute_cooling/5]).

%% Параметры эксперимента
-define(T_ENV,     20.0).   %% температура среды, °C
-define(K,         0.05).   %% коэффициент остывания, 1/с
-define(T_TARGET,  40.0).   %% целевая температура, °C
-define(TOL,       1.0e-6). %% допуск по значению функции
-define(MAX_ITER,  1000).   %% максимум итераций бисекции
-define(T_MAX,     1000.0). %% верхняя граница времени поиска, с

%%====================================================================
%% Точка входа
%%====================================================================
main(_Args) ->
    T0List = [100.0, 80.0, 60.0, 120.0, 90.0],
    io:format("Spawning ~p processes for parallel cooling calculation...~n",
              [length(T0List)]),

    Parent = self(),   %% ← вот это ключевое

    Pids = [ spawn(fun() ->
                   compute_cooling(Parent, T0, ?T_ENV, ?K, ?T_TARGET)
               end)
             || T0 <- T0List ],

    io:format("Spawned PIDs: ~p~n", [Pids]),
    Results = collect(length(Pids), []),
    print_table(Results).

%%====================================================================
%% Рабочий процесс: считает время остывания для одной T0
%%====================================================================
compute_cooling(Parent, T0, T_env, K, T_target) ->
    Result =
        case T0 > T_target andalso T_target > T_env of
            true ->
                F = fun(T) -> temp_at(T0, T_env, K, T) - T_target end,
                {ok, bisection(F, 0.0, ?T_MAX, ?TOL, 0, ?MAX_ITER)};
            false ->
                %% физически некорректная пара (T0, T_target)
                invalid
        end,
    Parent ! {cooling_result, self(), T0, Result}.

%% Температура в момент T по закону Ньютона
temp_at(T0, T_env, K, T) ->
    T_env + (T0 - T_env) * math:exp(-K * T).

%%====================================================================
%% Метод бисекции
%%====================================================================
bisection(_F, A, B, _Tol, Iter, MaxIter) when Iter >= MaxIter ->
    (A + B) / 2.0;
bisection(F, A, B, Tol, Iter, MaxIter) ->
    Mid  = (A + B) / 2.0,
    FMid = F(Mid),
    case abs(FMid) < Tol of
        true  -> Mid;
        false ->
            FA = F(A),
            case FA * FMid < 0 of
                true  -> bisection(F, A, Mid, Tol, Iter + 1, MaxIter);
                false -> bisection(F, Mid, B, Tol, Iter + 1, MaxIter)
            end
    end.

%%====================================================================
%% Приём сообщений от рабочих процессов
%%====================================================================
collect(0, Acc) ->
    Acc;
collect(N, Acc) ->
    receive
        {cooling_result, _Pid, T0, Result} ->
            collect(N - 1, [{T0, Result} | Acc])
    after 10000 ->
        io:format("Timeout while waiting for results~n"),
        Acc
    end.

%%====================================================================
%% Вывод таблицы
%%====================================================================
print_table(Results) ->
    %% Сортировка по T0 (по убыванию — «горячее дольше остывает»)
    Sorted = lists:sort(fun({A, _}, {B, _}) -> A > B end, Results),
    io:format("~n=== Newton's Cooling Times ===~n"),
    io:format("T_env = ~.1f, k = ~.3f, T_target = ~.1f~n~n",
              [?T_ENV, ?K, ?T_TARGET]),
    io:format("~-12s ~-18s~n", ["T0 (C)", "Time (s)"]),
    io:format("~s~n", [lists:duplicate(32, $-)]),
    lists:foreach(fun({T0, Result}) ->
        case Result of
            {ok, Time} ->
                io:format("~-12.2f ~-18.4f~n", [T0, Time]);
            invalid ->
                io:format("~-12.2f ~-18s~n", [T0, "N/A"])
        end
    end, Sorted),
    io:format("~n").