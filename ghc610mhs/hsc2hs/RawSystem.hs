-- rawSystem, which MicroHs's System.Cmd lacks (it has only system), for
-- hsc2hs: it runs gcc and the program gcc made. Arguments single-quoted for sh.
module RawSystem(rawSystem) where
import System.Exit
import System.Process (system)

rawSystem :: String -> [String] -> IO ExitCode
rawSystem prog args = system (unwords (map quote (prog : args)))
  where quote s = "'" ++ concatMap (\c -> if c == '\'' then "'\\''" else [c]) s ++ "'"
