-- The part of unix's System.Posix.Signals that GHC 6.10.4's Panic uses to
-- turn ^C and SIGQUIT into an exception. MicroHs has no signal handling, so
-- installing a handler does nothing.
module System.Posix.Signals(Signal, SignalSet, Handler(..), installHandler,
                            sigINT, sigQUIT) where
import Foreign.C.Types(CInt)

type Signal = CInt
type SignalSet = ()
data Handler = Default | Ignore | Catch (IO ()) | CatchOnce (IO ())

sigINT, sigQUIT :: Signal
sigINT = 2
sigQUIT = 3

installHandler :: Signal -> Handler -> Maybe SignalSet -> IO Handler
installHandler _ _ _ = return Default
