# restrictR (development version)

* `require_unique()`, `require_one_of()` and `require_no_na()` fail with a
  validation error on a function, environment, formula or other language
  object. Lists are still accepted. `require_unique()` checks a data.frame row
  by row and reports duplicated matrix rows as rows; `require_one_of()` rejects one with a type error.
* `require_finite()` fails with a validation error on a list, data.frame or
  function.
* `require_contains()` and `require_set_equal()` ignore `NA` in `values`, as
  they already did in the validated value.
* `require_length()`, `require_length_min()`, `require_length_max()`,
  `require_nrow_min()` and `require_ncol_min()` check when the step is added
  that `n` is a single non-negative whole number. They and `require_nchar()`
  accept counts beyond the integer range, such as `3e9`.
* `require_dim()` accepts dimensions that are all `NA`.
* Formula steps accept namespace-qualified objects:
  `~ sum(sapply(newdata, base::is.numeric))` depends on `newdata` only.
  Parameters of an anonymous function and names the formula assigns before
  reading them are no longer context dependencies. The error for a missing dependency gives the
  qualified spelling when a package object of that name exists.
* `require_length_matches()`, `require_nrow_matches()` and
  `require_ncol_matches()` fail with a validation error when the formula gives
  a fractional, infinite or very large count.
* A long formula gives a single-line step label, so `steps()`,
  `as_contract_text()` and `as_contract_block()` work with it.
* Validators drop unnamed context arguments also when named ones are present.
* `fail()` joins a `found` of several values into one message.

# restrictR 0.3.0

* New character steps `require_pattern()`, `require_nchar()` and
  `require_nonempty()`.
* New structure steps `require_ncol_min()`, `require_ncol_matches()`,
  `require_dim()`, `require_names()` (modes `"identical"`, `"subset"`,
  `"superset"`, `"permutation"`), `require_unique_names()` and
  `require_sorted()`. `require_has_cols()` is the `"superset"` case of the
  same comparison. A matrix is checked with `require_class("matrix")`.
* New set and factor steps `require_contains()`, `require_set_equal()`,
  `require_levels()` and `require_disjoint()`. `require_one_of()` is the subset
  test for vectors.
* New file-system steps `require_file_exists()`, `require_dir_exists()`,
  `require_readable()` and `require_writable()`.
* New `require_function()` checks callback arguments by argument names or
  call signature. `require_custom()` now requires a function callable with
  three positional arguments.
* New testthat expectations `expect_valid()` and `expect_invalid()`.
* New `steps()` returns the label, context dependencies and parameters of every
  step as a data.frame.
* `require_nrow_min()` and `require_nrow_matches()` also accept matrices.
* `require_integer()` rejects `Inf` and `-Inf` in both modes.
* Formula steps no longer treat the member name in `ref$id` as a context
  dependency, nor `.value` and `.name`.
* The failure message of a step is its label, so the two cannot differ:
  `require_unique()` reports `must contain unique values` and
  `require_one_of()` reports `must be one of: ...`.
* New `require_col(col, validator)` lifts any validator onto a data.frame
  column with path-aware errors (`newdata$age: ...`). It replaces
  `require_col_numeric()`, `require_col_character()`, `require_col_between()`
  and `require_col_one_of()`, which are removed: write
  `require_col("x", restrict("x") |> require_numeric())` instead.
* New `require_each()` and `require_fields()` validate every element, or
  named fields, of a list (`layers[[2]]`, `opts$alpha`).
* New `allow_null()` marks an optional argument: `NULL` passes, otherwise all
  steps apply.
* New `require_valid()` includes another validator's steps and
  `require_any()` accepts a value that satisfies at least one alternative.
* `require_between()` now accepts `Date`, `POSIXct`, `difftime` and ordered
  factor values and bounds.
* `require_nrow_min()` and `require_nrow_matches()` fail with a path-aware
  error on non-data.frame input, and `require_length_matches()` /
  `require_nrow_matches()` reject formulas that do not evaluate to a single
  non-NA number.
* With `.on_fail = "all"`, a type or structure failure on a path is reported
  once instead of once per step. The aggregated message lists at most 20
  failures; the full list stays in `$failures`.

# restrictR 0.2.0

* New step `require_class()`: assert any class (e.g. `factor`, `Date`,
  `POSIXct`, fitted-model objects) through one verb, with `exact` for a
  strict first-class match.
* Validators gain `.on_fail = "all"`: run every step and report all
  violations in one aggregated error instead of stopping at the first.
* New non-throwing helpers `is_valid()` (logical predicate) and
  `validation_errors()` (character vector of failure messages, empty when
  the value passes).
* Formula steps (`require_length_matches()`, `require_nrow_matches()`) now
  resolve non-base functions such as `median()`, `sd()`, and package
  exports. Data names are still taken only from explicit context.
* `fail()` now signals a structured `restrictR_failure` condition carrying
  `path`, `found`, and `at`, so failures can be collected and inspected
  programmatically.

# restrictR 0.1.2

* New steps: `require_scalar()`, `require_not_null()`, `require_unique()`,
  `require_named()`.
* New steps: `require_positive()` and `require_negative()` with `strict`
  argument (non-strict by default).
* `require_integer()` gains a `strict` argument. Default (`strict = FALSE`)
  accepts any numeric whole number; `strict = TRUE` requires the R `integer`
  type.

# restrictR 0.1.1

* Export `fail()` so custom steps produce canonical structured errors.
* `as_contract_text()` now capitalizes every sentence, not just the first.
* `require_between()` and `require_one_of()` omit the `At:` line for scalar
  values where it adds no information.
* Vignette: added "Data Frame with Mixed Constraints" section, surfaced
  immutability in the overview, updated custom step examples to use `fail()`.
* Documentation: tightened prose in the overview and examples.

# restrictR 0.1.0

* Initial release.
* Core constructor: `restrict()` for building composable validators.
* Building blocks: `require_df()`, `require_numeric()`, `require_character()`,
  `require_length()`, `require_length_matches()`, `require_nrow_min()`,
  `require_has_cols()`, `require_col_numeric()`, `require_col_character()`,
  `require_col_range()`, `require_range()`, `require_one_of()`.
* Dependent validation via one-sided formulas with explicit context passing.
* Path-aware error messages (e.g. `newdata$x2 must be numeric`).
* `as_contract_text()` for roxygen-compatible documentation.
