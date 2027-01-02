import Composition
import Coordination
import Lean.Elab.Command
/-! Every theorem of the two libraries, and the axioms any of them rests on. `lake env lean Audit.lean` -/
open Lean Elab Command
run_cmd do
  let env ← getEnv
  let mut n := 0
  let mut used : Array Name := #[]
  for (name, info) in env.constants.toList do
    let some i := env.getModuleIdxFor? name | continue
    let m := env.header.moduleNames[i.toNat]!
    unless (`Composition).isPrefixOf m || (`Coordination).isPrefixOf m do continue
    if info matches .thmInfo _ then
      n := n + 1
      for a in ← liftCoreM (collectAxioms name) do
        unless used.contains a do used := used.push a
  logInfo m!"{n} theorems; axioms used: {used}"
