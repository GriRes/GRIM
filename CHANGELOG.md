# Changelog

All notable changes to GRIM will be documented in this file.

## [4.0.0] - 2026-11

First public release after 3.0.0. The main addition is restoration
planning for systems with AI data centers (AIDC): GRIM decides when and
how each data center is reconnected, together with generator start-up and
the pickup of the other critical loads. Everything in 3.0.0 is kept.
Results of existing studies are unchanged: every new constraint is off by
default.

### Added

- **AIDC / LEG load model** (`LEG_UpdateState`, `LEG_PrepareStep`,
  `LEG_CommitStep`, `LEG_AnyPending`, `GRMs_GetData_LEG`): loads with
  embedded backup generation, such as AI data centers. The model tracks
  the remaining fuel, reconnects the load to the grid in ramp steps,
  orders loads by urgency, and marks a load as cold-started when its fuel
  is exhausted. Data come from an optional `<System>_leg.txt` file
  (10 columns). All three solvers support the new target type.
- **AIDC report and plot** (`GRIM_ReportLEG`, `GRIM_PlotLEG`) and a
  **PSCAD/EMT interface** (`LEG_LogPSCAD`): per-step Thevenin equivalent
  (Ssc, Rth, Xth) at each AIDC bus, written to `Monitoring/PSCAD_log.csv`.
- **Frequency/RoCoF load-pickup constraint** (`Constraints/GRIM_FreqCheck`):
  a candidate pickup dP is rejected if
  `dP > FreqMargin * 2 * RoCoFmax * sum(H_i * S_i) / SysFreq`, summed over
  the online units that are not cranking. Off by default
  (`EnableFreqCheck = false`). Parameters: `RoCoFmax`, `SysFreq`,
  `FreqMargin`, `DefaultInertiaH` (Section J of `GRIM_Config`). The
  Markdown report gains a "Frequency Security" section when the constraint
  is on.
- **Validation Mode** (`GRIM_Solver_Validate`, `GRIM_ValidationDialog`):
  checks a user-specified restoration sequence step by step instead of
  searching for one. Options: stop at the first infeasible step or skip it
  and continue, and auto-complete the remaining targets with the backtrack
  logic. A validation table is added to the Markdown report.
- **Partial-Blackout Mode** (`GRIM_PartialBlackoutDialog`,
  `GRIM_CheckConnectivity`, `GRIM_ValidateInitialState`): restoration
  starts from a partially energized island. The island must be connected,
  and its initial state must pass an OPF before the solver starts.
  `GRIM_Run` accepts `configOverride.PartialBlackout`
  (`InitOnBuses`, `InitOnLines`, `InitOnTrans`, `ExtraLoads`).
- **Generator inertia constant H**: optional 13th column of
  `<System>_gen.txt`. A missing or invalid value falls back to
  `DefaultInertiaH` (4.0 s) with a warning. The Data Editor shows and
  saves the column.
- **Frequency tab in the Settings dialog** (`GRIM_Settings`): the five
  frequency parameters are set in the GUI. An inadmissible entry is
  discarded and the previous value is kept. A profile saved without these
  parameters is completed with the defaults.
- **Input checking** (`GRIM_CheckInputs`): before a run starts, GRIM checks
  that the system folder and its seven data files exist, that every row
  was read in full, that IDs are unique, that every bus reference points
  to an existing bus, and that data and settings hold admissible values.
  All problems are reported in one `GRIM:Input` error that names the file,
  the item and the rule. Valid inputs are not affected.
- **Config Profile dropdown** in the main GUI window, a "No Solution"
  outcome banner, and a Settings menu.
- **Regression harness** (`GRIM_TestRegression`): 16 scenarios compared
  with a golden file (`Monitoring/regression_golden.csv`), including one
  scenario whose expected value is a hand calculation.
- **Physical-invariant checker** (`Constraints/GRIM_PhysicsAsserts`):
  time, on/off states, RoCoF limits and AIDC state are checked on every
  committed step sequence, independently of the golden file.
- **Unit tests of the frequency check** (`Constraints/GRIM_TestFreqCheck`,
  17 assertions).
- **GUI smoke test** (`GRIM_TestGUISmoke`): nine checks that drive the GUI
  and its dialogs through their callbacks.
- **Robustness test** (`GRIM_TestRobustness`): 150 cases. Every bundled
  system with both solvers and with the frequency constraint, settings
  variants, Validation and Partial-Blackout modes, wrong arguments and
  settings, and faulty data files.
- **New test systems**: Grid7DC, Grid7RF, IEEE30DC, IEEE30RF (AIDC loads),
  Grid7FC (uniform H = 5.0 s, for the hand calculation). Grid39 and IEEE30
  carry per-unit H values.
- **User Manual, Version 4.0.0** (`Doc/GRIM_Manual_v4.0.0.pdf`, source in
  `Doc/manual_v4/`): 96 pages. New chapters on Validation Mode,
  Partial-Blackout Mode, AIDC/LEG modeling, the frequency constraint and
  input checking, an algorithms part, six worked examples, and appendices
  on configuration, data file formats and the test programs.

### Changed

- An unknown solver name is now an error. Version 3.0.0 replaced it by
  `backtrack` with a warning.
- The Data Editor adds the `H` column, with the default 4.0 s, when it
  saves a generator file that has none. Computed results do not change.
- Contact information lists fyhou@vt.edu and yunhe.hou@gmail.com, the
  Virginia Tech profile page and the author's homepage (file headers, GUI
  About page, startup banner, README, NOTICE, manual).
- Version headers of all source files read "Version 4.0.0".

### Fixed

- **Backtracking search could run without end.** When all generators were
  online and a remaining critical load or AIDC load could never be picked
  up, the solver took waiting steps, failed, undid the last waiting step
  and repeated the same sequence. A waiting step is no longer undone, and
  the run ends as incomplete. Observed on Grid57 with the frequency
  constraint at its default setting. The same change is made in the
  auto-complete part of Validation Mode.
- A network without any usable line (transformers only) raised an internal
  error in `GRMs_Preprocessing`.
- A faulty row in a `leg` file raised an internal error in
  `GRMs_GetData_LEG`. It is now reported as an input error.
- `GRIM_TestGUISmoke` could wait for keyboard input in the MATLAB desktop,
  because `git diff` opened a pager.
- The GUI did not run `GRMs_PathAdd` at start-up and printed a path warning
  in its console. The script is now run correctly.
- A MATLAB warning replayed in the GUI console carried control characters.
  They are removed before the line is shown.
- For an input error, the GUI outcome banner shows the first line of the
  message and the console lists every problem without a call stack.

### Known limitations

- The RoCoF criterion uses the initial slope of the aggregated swing
  equation. It does not model the frequency nadir, governor response or
  under-frequency load shedding. Inertia is weighted by rated capacity.
- Two or more black-start units form separate islands. Synchronization of
  islands is not modeled.
- In Validation Mode, each ramp step of an AIDC load needs its own
  sequence entry unless auto-complete is used.
- `GRIM_PhysicsAsserts` does not check bus voltages, because the voltage
  of each step is not stored. Voltage limits are enforced inside each OPF.
- `GRM1_EnergizePath` runs one shortest-path search per energized bus.
  This is adequate for the bundled systems.

## [3.0.0] - 2026

### Added
- Full GUI-based restoration workflow (GRIM_GUI)
- Interactive data editor (GRIM_DataEditor)
- Generation viewer with real-time monitoring (GRIM_GenViewer)
- Step-by-step restoration viewer (GRIM_StepViewer)
- Backtracking solver (GRIM_Solver_Backtrack)
- Greedy solver (GRIM_Solver_Greedy)
- Comprehensive report export to Markdown (GRIM_ReportExport)
- Power flow plotting and analysis (GRIM_PlotPower)
- Settings management interface (GRIM_Settings)
- AC-OPF integration with reactive power limits
- Comprehensive test suite (GRIM_TestSuite with Config, Logic, OPF, QModel, and Stress tests)
- HITS logging system (HITS_Logger)
- Support for IEEE 14, 30, 39, 57, 118 bus systems; RTS-24; and custom grids
- User manual (GRIM_Manual_v3.0.0.pdf)

### Changed
- Complete rewrite from HITS/GRM codebase
- Open-source release under GPL-3.0 dual license
