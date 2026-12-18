{-# LANGUAGE ScopedTypeVariables #-}

-- |
-- Задание 2. Haskell — Конкурентный кэш с однократным вычислением.
--
-- Кэш защищён двумя уровнями MVar:
--   * внешний MVar — мьютекс на таблицу ключей (Map Key (MVar Value));
--   * внутренний MVar — «ячейка» результата для конкретного ключа.
--
-- Свойство single-flight: для каждого ключа ровно один поток запускает
-- вычисление и кладёт результат в его MVar через putMVar. Остальные потоки,
-- обратившиеся к этому ключу, делают readMVar и ждут, пока значение появится.
module Main where

import Control.Concurrent
import Control.Concurrent.MVar
import Control.Monad
import Data.List (sortBy)
import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Ord (comparing)
import System.IO

-- ---------------------------------------------------------------------------
-- Кэш: внешний MVar защищает Map; каждый ключ отображается на MVar,
-- содержащий результат.
-- ---------------------------------------------------------------------------
type Cache k v = MVar (Map k (MVar v))

newCache :: IO (Cache k v)
newCache = newMVar Map.empty

-- | Получить значение по ключу.
-- Возвращает пару (computed, value), где computed = True только у того
-- потока, который действительно выполнил вычисление.
cacheGet :: Ord k => Cache k v -> (k -> IO v) -> k -> IO (Bool, v)
cacheGet cache compute k = do
  -- Атомарно: либо находим существующий MVar, либо создаём новый.
  -- isCreator = True ровно у одного потока на ключ.
  (mv, isCreator) <- modifyMVar cache $ \m ->
    case Map.lookup k m of
      Just mv -> return (m, (mv, False))
      Nothing -> do
        mv <- newEmptyMVar
        return (Map.insert k mv m, (mv, True))
  if isCreator
    then do
      -- Мы первые — вычисляем и публикуем результат.
      v <- compute k
      putMVar mv v
      return (True, v)
    else do
      -- Кто-то уже вычисляет (или вычислил) — ждём готовый MVar.
      v <- readMVar mv
      return (False, v)

-- ---------------------------------------------------------------------------
-- Демонстрация: 10 потоков, 3 ключа
-- ---------------------------------------------------------------------------
main :: IO ()
main = do
  hSetBuffering stdout LineBuffering
  putStrLn "=== Конкурентный кэш: 10 потоков, 3 ключа ==="
  putStrLn ""

  cache      <- newCache :: IO (Cache String Int)
  counterRef <- newMVar (Map.empty :: Map String Int)

  -- «Дорогое» вычисление с имитацией задержки и счётчиком фактических
  -- вычислений по каждому ключу.
  let compute :: String -> IO Int
      compute key = do
        modifyMVar_ counterRef $ \c ->
          return (Map.insertWith (+) key 1 c)
        threadDelay 300000  -- 0.3 с
        return $ case key of
          "alpha" -> 100
          "beta"  -> 200
          "gamma" -> 300
          _       -> 0

  let keys        = ["alpha", "beta", "gamma"]
      assignments = zip [1 .. 10 :: Int] (cycle keys)

  -- Запускаем 10 потоков; между запусками небольшая задержка, чтобы
  -- вывод был детерминированным: потоки 1..3 первыми успевают занять
  -- ключи alpha, beta, gamma.
  resultVars <- forM assignments $ \(tid, key) -> do
    resVar <- newEmptyMVar
    _ <- forkIO $ do
      (computed, val) <- cacheGet cache compute key
      putMVar resVar (tid, key, computed, val)
    threadDelay 20000  -- 20 мс
    return resVar

  results <- mapM takeMVar resultVars
  let sorted = sortBy (comparing (\(t, _, _, _) -> t)) results

  forM_ sorted $ \(tid, key, computed, val) -> do
    let suffix  = if computed then "" else " (из кэша)"
        keyPart = "\"" ++ key ++ "\"" ++ replicate (6 - length key) ' '
    putStrLn $ "Поток " ++ padR (show tid) 2
            ++ " запросил ключ " ++ keyPart
            ++ "→ " ++ show val ++ suffix

  putStrLn ""
  putStrLn "=== Статистика вычислений ==="
  counts <- readMVar counterRef
  forM_ keys $ \k -> do
    let n = Map.findWithDefault 0 k counts
    putStrLn $ "\"" ++ padR k 5 ++ "\": вычислено " ++ show n ++ " раз"

  let allOnce = all (\k -> Map.findWithDefault 0 k counts == 1) keys
  putStrLn ""
  putStrLn $ "Все ключи вычислены ровно один раз: " ++ show allOnce

padR :: String -> Int -> String
padR s n = s ++ replicate (n - length s) ' '