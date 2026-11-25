-- hslibs' Foreign: ForeignObj from PrelForeign, and the withMany, withArray0,
-- nullPtr and Ptr that main/SysTools.lhs's private rawSystem (under
-- __GLASGOW_HASKELL__ < 603) imports, which are MicroHs's own.
module Foreign(module PrelForeign, module Foreign.Ptr,
               module Foreign.Marshal.Utils, module Foreign.Marshal.Array,
               module Foreign.Storable) where
import PrelForeign
import Foreign.Ptr
import Foreign.Marshal.Utils
import Foreign.Marshal.Array
import Foreign.Storable
