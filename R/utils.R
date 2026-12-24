#' Format a Validation Error
#'
#' Produces a consistently formatted error message and stops execution.
#' Intended for use inside custom validation steps created with
#' [require_custom()], so they produce the same structured errors as built-in
#' steps.
#'
#' Format: `path: message`, with optional `Found:` and `At:` lines.
#'
#' @param path the full path (e.g. `"x"` or `"newdata$x2"`).
#' @param message the specific failure message.
#' @param found optional value to show on a `Found:` line.
#' @param at optional integer positions to show on an `At:` line.
#'
#' @return No return value. Called for its side effect: it signals a classed
#'   `restrictR_failure` condition (an error) carrying `path`, `message`, and
#'   the optional `found` and `at` details.
#'
#' @examples
#' # fail() signals an error; wrap in try() to show the formatted message
#' try(fail("x", "must be positive", found = -3, at = 2L))
#'
#' @family core
#' @export
fail <- function(path, message, found = NULL, at = NULL) {
  stop(restrictR_failure(path, message, found = found, at = at))
}


#' Build a Structured Validation-Failure Condition
#'
#' Creates the classed condition raised by [fail()]. Carries both the
#' formatted message and the structured fields (`path`, `detail`, `found`,
#' `at`) so callers can collect failures (`.on_fail = "all"`) or inspect them
#' programmatically without parsing strings.
#'
#' @inheritParams fail
#'
#' @param precondition logical; if `TRUE` the condition also inherits from
#'   `restrictR_precondition`: a type or structure guard that other steps on the
#'   same path rely on. In `.on_fail = "all"` mode only the first precondition
#'   failure per path is reported.
#'
#' @return A condition of class `c("restrictR_failure", "error", "condition")`,
#'   prefixed with `"restrictR_precondition"` for precondition failures.
#'
#' @noRd
restrictR_failure <- function(path, message, found = NULL, at = NULL,
                              precondition = FALSE) {
  msg <- sprintf("%s: %s", path, message)
  if (!is.null(found)) {
    msg <- paste0(msg, "\n  Found: ", paste(found, collapse = ", "))
  }
  if (!is.null(at)) {
    if (length(at) <= 5L) {
      msg <- paste0(msg, "\n  At: ", paste(at, collapse = ", "))
    } else {
      msg <- paste0(msg, sprintf("\n  At: %s (and %d more)",
                                 paste(at[1:5], collapse = ", "),
                                 length(at) - 5L))
    }
  }
  structure(
    class = c(if (precondition) "restrictR_precondition",
              "restrictR_failure", "error", "condition"),
    list(message = msg, call = NULL,
         path = path, detail = message, found = found, at = at)
  )
}


#' Signal a Precondition Failure
#'
#' Like [fail()], for type and structure guards that value-level steps depend
#' on. Used by the shared guards and the built-in type steps.
#'
#' @inheritParams fail
#'
#' @noRd
fail_precondition <- function(path, message, found = NULL, at = NULL) {
  stop(restrictR_failure(path, message, found = found, at = at,
                         precondition = TRUE))
}


#' Combine Several Validation Failures
#'
#' Aggregates the individual `restrictR_failure` conditions collected in
#' `.on_fail = "all"` mode into a single error whose message lists every
#' `path: message`. The component conditions are retained in `$failures` for
#' programmatic inspection.
#'
#' @param failures a list of `restrictR_failure` conditions.
#' @param max_shown maximum number of failures written into the message; the
#'   condition keeps all of them in `$failures`.
#'
#' @return A condition of class `c("restrictR_failures", "error", "condition")`.
#'
#' @noRd
restrictR_failures <- function(failures, max_shown = 20L) {
  n <- length(failures)
  header <- sprintf("%d validation failure%s:", n, if (n == 1L) "" else "s")
  shown <- failures[seq_len(min(n, max_shown))]
  body <- paste(vapply(shown, conditionMessage, character(1L)),
                collapse = "\n")
  if (n > max_shown) {
    body <- paste0(body, sprintf("\n... and %d more", n - max_shown))
  }
  structure(
    class = c("restrictR_failures", "error", "condition"),
    list(message = paste0(header, "\n", body), call = NULL,
         failures = failures)
  )
}


#' Evaluate a Formula in Explicit Context
#'
#' Evaluates the RHS of a formula using only the named arguments passed to the
#' validator. Never searches parent frames. The evaluation environment includes:
#' - All named `...` arguments from the validator call (e.g. `newdata`)
#' - `.value`: the value being validated
#' - `.name`: the restriction name
#'
#' @param formula a one-sided formula (e.g. `~ nrow(newdata)`).
#' @param value the value being validated.
#' @param name the restriction name.
#' @param ctx named list of context values passed as `...` to the validator.
#'
#' @return The evaluated result.
#'
#' @noRd
eval_formula <- function(formula, value, name, ctx) {
  expr <- formula[[2L]]
  env_data <- c(ctx, list(.value = value, .name = name))
  # Parent is the formula's own environment so functions (median, sd, package
  # exports) resolve from where the formula was written. Data names are not
  # silently picked up from it: every free variable of the formula is a declared
  # dep, enforced present in `ctx` (the child env) before this runs, so the
  # explicit binding always shadows the parent.
  env <- list2env(env_data, parent = environment(formula) %||% baseenv())
  tryCatch(
    eval(expr, envir = env),
    error = function(e) {
      vars <- formula_vars(expr)
      missing_vars <- vars[!vars %in% names(env_data)]
      hint <- if (length(missing_vars) > 0L) {
        sprintf(
          "; pass `%s` as a named argument to the validator",
          paste(missing_vars, collapse = "`, `")
        )
      } else {
        ""
      }
      fail(name, sprintf(
        "cannot evaluate `%s`: %s%s",
        deparse_line(expr), conditionMessage(e), hint
      ))
    }
  )
}


#' Expression as a Single Line of Text
#'
#' `deparse()` splits a long expression over several strings; labels and
#' messages need exactly one.
#'
#' @param expr a language object.
#'
#' @return character(1)
#'
#' @noRd
deparse_line <- function(expr) {
  paste(trimws(deparse(expr, width.cutoff = 500L)), collapse = " ")
}


#' Name of the Function a Call Invokes
#'
#' @param x a call.
#'
#' @return character(1); `""` when the function is itself computed by a call.
#'
#' @noRd
call_name <- function(x) {
  fn <- x[[1L]]
  if (is.symbol(fn)) as.character(fn) else ""
}


#' Calls Whose Assignments Stay Inside Them
#'
#' A name assigned inside one of these calls is not bound after it: the code
#' runs in another environment, is not evaluated, or may be left early.
#'
#' @noRd
enclosed_calls <- c("local", "with", "within", "evalq", "quote", "bquote",
                    "substitute", "expression", "~", "repeat")


#' Free Variables of Expressions Evaluated in Order
#'
#' @param xs list of language objects.
#' @param bound names already bound.
#'
#' @return see `scan_vars()`.
#'
#' @noRd
scan_sequence <- function(xs, bound) {
  free <- character(0L)
  for (i in seq_along(xs)) {
    part <- scan_vars(xs[[i]], bound)
    free <- c(free, part$free)
    bound <- part$bound
  }
  list(free = free, bound = bound)
}


#' Free Variables of an Expression
#'
#' Walks `x` in evaluation order. A name counts as bound from the point where
#' it is certain to have been assigned: after a plain assignment (`y <- 1`,
#' `y = 1`) or a `for` loop over it, and after an `if` when both branches
#' assign it. Assignments in a loop body, in the right side of `&&` / `||`, in
#' a `switch()` branch or in one of `enclosed_calls` bind only inside.
#'
#' @param x a language object.
#' @param bound names already bound.
#'
#' @return list with `free`, the names read while unbound, and `bound`, the
#'   names bound after `x` was evaluated.
#'
#' @noRd
scan_vars <- function(x, bound) {
  if (is.symbol(x)) {
    nm <- as.character(x)
    read <- nzchar(nm) && !nm %in% bound
    return(list(free = if (read) nm else character(0L), bound = bound))
  }
  if (!is.call(x)) return(list(free = character(0L), bound = bound))

  head <- call_name(x)
  args <- as.list(x)[-1L]

  if (head %in% c("::", ":::")) {
    return(list(free = character(0L), bound = bound))
  }
  if (head == "function") {
    params <- as.list(args[[1L]])
    body <- scan_vars(args[[2L]], c(bound, names(params)))
    defaults <- scan_sequence(params, body$bound)
    return(list(free = c(defaults$free, body$free), bound = bound))
  }
  if (head %in% c("<-", "=") && length(args) == 2L) {
    if (is.symbol(args[[1L]]) || is.character(args[[1L]])) {
      value <- scan_vars(args[[2L]], bound)
      return(list(free = value$free,
                  bound = c(value$bound, as.character(args[[1L]]))))
    }
    return(scan_sequence(rev(args), bound))
  }
  if (head == "for") {
    over <- scan_vars(args[[2L]], bound)
    inside <- c(over$bound, as.character(args[[1L]]))
    body <- scan_vars(args[[3L]], inside)
    return(list(free = c(over$free, body$free), bound = inside))
  }
  if (head %in% c("if", "while", "&&", "||", "switch") && length(args) > 0L) {
    first <- scan_vars(args[[1L]], bound)
    rest <- lapply(args[-1L], scan_vars, bound = first$bound)
    both <- head == "if" && length(rest) == 2L
    return(list(
      free = c(first$free, unlist(lapply(rest, function(r) r$free))),
      bound = if (both) intersect(rest[[1L]]$bound, rest[[2L]]$bound) else
        first$bound
    ))
  }

  if (head %in% c("$", "@") && length(args) == 2L) args <- args[1L]
  out <- scan_sequence(c(if (is.call(x[[1L]])) list(x[[1L]]), args), bound)
  if (head %in% enclosed_calls) out$bound <- bound
  out
}


#' Variables a Formula Reads
#'
#' Walks the parse tree and returns the free variables: the symbols evaluated
#' as variables that the expression does not bind itself. Not variables are
#' the name of a called function, the member name after `$` or `@` (`ref$id`
#' reads `ref`), a namespace-qualified object (`stats::median`), the
#' parameters of an anonymous function inside its body, and names the
#' expression assigns before it reads them (`y <- 1`, a `for` variable).
#'
#' @param x a language object (the formula body).
#'
#' @return character vector of unique variable names.
#'
#' @noRd
formula_vars <- function(x) {
  unique(scan_vars(x, character(0L))$free)
}


#' Context Names a Formula Depends On
#'
#' The variables of the formula body, without `.value` and `.name`, which
#' `eval_formula()` always supplies.
#'
#' @param formula a one-sided formula.
#'
#' @noRd
formula_deps <- function(formula) {
  setdiff(formula_vars(formula[[2L]]), c(".value", ".name"))
}


#' Qualified Name of a Package Object
#'
#' Looks `nm` up from `env` the way evaluation would. When the first binding
#' found belongs to a package, returns the `pkg::nm` spelling that reads it.
#' A function imported by a package is spelled with the namespace that defines
#' it.
#'
#' @param nm character(1) object name.
#' @param env environment the lookup starts from.
#'
#' @return character(1), or `NULL` when `nm` is unbound or bound outside a
#'   package (for example in the global environment).
#'
#' @noRd
qualified_name <- function(nm, env) {
  while (!identical(env, emptyenv()) &&
         !exists(nm, envir = env, inherits = FALSE)) {
    env <- parent.env(env)
  }
  if (identical(env, emptyenv())) return(NULL)
  if (startsWith(environmentName(env), "imports:")) {
    home <- environment(get(nm, envir = env, inherits = FALSE))
    if (!is.null(home)) env <- topenv(home)
  }
  pkg <- if (identical(env, baseenv()) || identical(env, .BaseNamespaceEnv)) {
    "base"
  } else if (isNamespace(env)) {
    if (nm %in% getNamespaceExports(env)) unname(getNamespaceName(env))
  } else if (startsWith(environmentName(env), "package:")) {
    sub("^package:", "", environmentName(env))
  }
  if (is.null(pkg)) return(NULL)
  deparse(call("::", as.name(pkg), as.name(nm)))
}


#' Qualified Spellings of a Formula's Dependencies
#'
#' A dependency whose name also resolves to a package object from the
#' formula's environment (`is.numeric`, `pi`) can be written `pkg::name` to
#' read that object instead of context. Used to explain a missing dependency.
#'
#' @param formula a one-sided formula.
#'
#' @return named character vector: dependency name to qualified spelling.
#'
#' @noRd
formula_dep_notes <- function(formula) {
  env <- environment(formula) %||% baseenv()
  notes <- lapply(formula_deps(formula), qualified_name, env = env)
  names(notes) <- formula_deps(formula)
  unlist(notes)
}


#' Format Column Path
#'
#' Creates a path-aware name like `newdata$x2`.
#'
#' @param name the validator name.
#' @param col the column name.
#'
#' @return character(1)
#'
#' @noRd
col_path <- function(name, col) {
  sprintf("%s$%s", name, col)
}


#' Require a Data Frame
#'
#' Shared guard for every check that indexes rows or columns. Fails with a
#' path-aware precondition error so a non-data.frame input never reaches
#' `nrow()` or `[[`.
#'
#' @param value the value being validated.
#' @param name the validator name (used for error paths).
#' @param what what is being checked, e.g. `"row count"` or `'column "x"'`.
#'
#' @noRd
check_df <- function(value, name, what) {
  if (!is.data.frame(value)) {
    fail_precondition(name, sprintf("must be a data.frame to check %s, got %s",
                                    what, class(value)[1L]))
  }
}


#' Evaluate a Formula to a Single Count
#'
#' Evaluates `formula` via `eval_formula()` and requires a single non-NA
#' number, so the comparison in the calling step is always well-defined.
#'
#' @inheritParams eval_formula
#' @param expr_text deparsed formula body, for the error message.
#'
#' @return the evaluated number.
#'
#' @noRd
eval_count <- function(formula, value, name, ctx, expr_text) {
  expected <- eval_formula(formula, value, name, ctx)
  if (!is.numeric(expected) || length(expected) != 1L || is.na(expected)) {
    fail(name, sprintf("`%s` must evaluate to a single non-NA number", expr_text),
         found = if (is.null(expected)) "NULL" else
           sprintf("%s of length %d", class(expected)[1L], length(expected)))
  }
  expected
}


#' Require a Type
#'
#' Shared guard for the type steps and for every check that depends on one.
#' Fails with a precondition error before any comparison, so a wrongly typed
#' input never falls through to R's coercion rules.
#'
#' @param x the value to check.
#' @param path the full path for error messages.
#' @param ok predicate `function(x)` returning `TRUE` for an acceptable type.
#' @param what the expected type as shown in the message, e.g. `"numeric"`.
#'
#' @noRd
check_type <- function(x, path, ok, what) {
  if (!ok(x)) {
    fail_precondition(path, sprintf("must be %s, got %s", what, class(x)[1L]))
  }
}


check_numeric <- function(x, path) check_type(x, path, is.numeric, "numeric")


check_character <- function(x, path) check_type(x, path, is.character, "character")


#' Require a Data Frame or Matrix
#'
#' Shared guard for the steps that read `dim()`.
#'
#' @inheritParams check_df
#'
#' @noRd
check_tabular <- function(value, name, what) {
  if (!is.data.frame(value) && !is.matrix(value)) {
    fail_precondition(name, sprintf(
      "must be a data.frame or matrix to check %s, got %s",
      what, class(value)[1L]))
  }
}


#' Kind of an Ordered Value
#'
#' @param x a vector.
#'
#' @return one of `"numeric"`, `"Date"`, `"POSIXct"`, `"difftime"`,
#'   `"ordered factor"`, or `NA_character_` when `x` has no usable order.
#'
#' @noRd
value_kind <- function(x) {
  if (inherits(x, "POSIXct")) return("POSIXct")
  if (inherits(x, "Date")) return("Date")
  if (inherits(x, "difftime")) return("difftime")
  if (is.ordered(x)) return("ordered factor")
  if (is.numeric(x)) return("numeric")
  NA_character_
}


#' Whether a Range Bound Is Unset
#'
#' `-Inf` / `Inf` are the defaults of the range steps and mean "no bound".
#'
#' @noRd
is_open_bound <- function(b) {
  is.numeric(b) && !inherits(b, "difftime") && length(b) == 1L && is.infinite(b)
}


#' Kind Shared by the Bounds of a Range
#'
#' Validates the bounds when a range step is built.
#'
#' @param lower,upper the range bounds.
#'
#' @return the common kind of the set bounds, or `NULL` when both are open.
#'
#' @noRd
bounds_kind <- function(lower, upper) {
  kinds <- character(0L)
  for (b in list(lower, upper)) {
    if (is_open_bound(b)) next
    kb <- value_kind(b)
    if (is.na(kb) || length(b) != 1L || is.na(b)) {
      stop("range bounds must be single non-NA numbers, Dates, POSIXct, ",
           "difftimes or ordered factor levels", call. = FALSE)
    }
    kinds <- c(kinds, kb)
  }
  if (length(unique(kinds)) > 1L) {
    stop(sprintf("range bounds must be of the same kind, got %s",
                 paste(kinds, collapse = " and ")), call. = FALSE)
  }
  if (length(kinds) == 0L) NULL else kinds[[1L]]
}


#' Format a Value for Messages
#'
#' @noRd
format_value <- function(x) {
  if (is.ordered(x) || is.numeric(x)) as.character(x) else format(x)
}


#' Check a Value Is Comparable With Range Bounds
#'
#' Shared guard for the range steps. Accepts numeric, `Date`, `POSIXct`,
#' `difftime` and ordered-factor values, and requires the value and the set
#' bounds to be the same kind, so a `Date` bound never meets a numeric value
#' through R's coercion rules.
#'
#' @param x the value to check.
#' @param lower,upper the range bounds.
#' @param path the full path for error messages.
#'
#' @return A list `x`, `lower`, `upper` ready for `<` / `>` (ordered factors as
#'   level positions; unset bounds of non-numeric kinds as `NULL`).
#'
#' @noRd
check_comparable <- function(x, lower, upper, path) {
  want <- bounds_kind(lower, upper)
  kind <- value_kind(x)
  if (is.na(kind) || (!is.null(want) && kind != want)) {
    fail_precondition(path, sprintf("must be %s, got %s",
                                    want %||% "numeric", class(x)[1L]))
  }
  prep <- function(b) {
    if (kind == "numeric") return(b)
    if (is_open_bound(b)) return(NULL)
    if (kind == "POSIXct") return(as.numeric(b))
    if (kind == "ordered factor") {
      if (!identical(levels(b), levels(x))) {
        fail_precondition(path, "must have the same levels as the range bounds")
      }
      return(as.integer(b))
    }
    b
  }
  list(x = switch(kind, "ordered factor" = as.integer(x),
                  POSIXct = as.numeric(x), x),
       lower = prep(lower), upper = prep(upper))
}


#' Positions Outside a Range
#'
#' @param p result of `check_comparable()`.
#' @param exclusive_lower,exclusive_upper whether each bound is exclusive.
#'
#' @return integer positions of elements outside the range (`NA` skipped).
#'
#' @noRd
range_violations <- function(p, exclusive_lower, exclusive_upper) {
  too_low <- if (is.null(p$lower)) FALSE else
    if (exclusive_lower) p$x <= p$lower else p$x < p$lower
  too_high <- if (is.null(p$upper)) FALSE else
    if (exclusive_upper) p$x >= p$upper else p$x > p$upper
  which(too_low | too_high)
}


#' Require a Vector
#'
#' Shared guard for the steps that test a value element by element. Atomic
#' vectors (factors, dates, matrices and arrays included), lists and `NULL`
#' pass. An expression vector or S4 object passes when `test` works on it, as
#' for an S4 class with its own `is.na()` or `duplicated()` method. Anything
#' else (a function, environment, symbol, call or formula) fails with a
#' precondition error instead of reaching `test`.
#'
#' @param value the value being validated.
#' @param name the full path for error messages.
#' @param what what is being checked, completing "to check ...".
#' @param test `function(value)`, the element-wise test the step applies.
#' @param tabular logical; whether a data.frame counts as a vector.
#'
#' @noRd
check_vector <- function(value, name, what, test, tabular = TRUE) {
  ok <- if (is.data.frame(value)) {
    tabular
  } else if (is.null(value) || is.atomic(value) || is.list(value)) {
    TRUE
  } else if (isS4(value) || is.expression(value)) {
    tryCatch(is.logical(test(value)), error = function(e) FALSE,
             warning = function(w) FALSE)
  } else {
    FALSE
  }
  if (!ok) {
    fail_precondition(name, sprintf("must be a vector to check %s, got %s",
                                    what, class(value)[1L]))
  }
}


#' Whether a Value Is a Single Count
#'
#' @param x the value to test.
#' @param infinite_ok logical; whether `Inf` counts (an open upper bound).
#'
#' @return `TRUE` for a single non-NA, non-negative whole number.
#'
#' @noRd
is_count <- function(x, infinite_ok = FALSE) {
  is.numeric(x) && length(x) == 1L && !is.na(x) && x >= 0 &&
    if (is.infinite(x)) infinite_ok else x == floor(x)
}


msg_no_na <- "must not contain NA"
msg_finite <- "must be finite"


#' Check for NA Values
#'
#' Shared helper for NA checking across type and column validators.
#'
#' Input that `check_vector()` does not accept fails its guard.
#'
#' @param x the vector to check.
#' @param path the full path for error messages (e.g. `"x"` or `"newdata$x2"`).
#'
#' @noRd
check_no_na <- function(x, path) {
  check_vector(x, path, "for NA", is.na)
  na_pos <- which(is.na(x))
  if (length(na_pos) > 0L) {
    fail(path, msg_no_na, at = na_pos)
  }
}


#' Check for NA and Non-Finite Values
#'
#' Shared helper used by `require_numeric()`.
#'
#' @param x the numeric vector to check.
#' @param path the full path for error messages.
#' @param no_na logical; check for NA.
#' @param finite logical; check for non-finite values.
#'
#' @noRd
check_na_finite <- function(x, path, no_na, finite) {
  if (no_na) check_no_na(x, path)
  if (finite) {
    non_finite <- which(!is.finite(x))
    if (no_na) non_finite <- setdiff(non_finite, which(is.na(x)))
    if (length(non_finite) > 0L) {
      fail(path, msg_finite, at = non_finite)
    }
  }
}


#' Evaluate a Formula to a Vector
#'
#' Evaluates `formula` via `eval_formula()` and requires an atomic vector (or
#' `NULL`), so the set comparison in the calling step is well-defined.
#'
#' @inheritParams eval_count
#'
#' @return the evaluated vector, factors converted to character.
#'
#' @noRd
eval_vector <- function(formula, value, name, ctx, expr_text) {
  other <- eval_formula(formula, value, name, ctx)
  if (!is.null(other) && !is.atomic(other)) {
    fail(name, sprintf("`%s` must evaluate to a vector", expr_text),
         found = class(other)[1L])
  }
  if (is.factor(other)) as.character(other) else other
}


#' Validate a One-Sided Formula Argument
#'
#' @param formula the argument to check.
#' @param example example shown in the error message.
#'
#' @noRd
check_one_sided <- function(formula, example) {
  if (!inherits(formula, "formula") || length(formula) != 2L) {
    stop(sprintf("`formula` must be a one-sided formula (e.g. %s)", example),
         call. = FALSE)
  }
}


#' Quote Values for Messages
#'
#' @param x vector of values; an empty one gives `"(none)"`.
#' @param max number of values shown before the list is cut with `...`.
#'
#' @noRd
quoted <- function(x, max = Inf) {
  x <- as.character(x)
  if (length(x) == 0L) return("(none)")
  out <- paste0('"', x[seq_len(min(length(x), max))], '"', collapse = ", ")
  if (length(x) > max) paste0(out, ", ...") else out
}


#' Count as Text
#'
#' Prints every digit, also for a count beyond the integer range.
#'
#' @param k a whole number or `Inf`.
#'
#' @noRd
format_count <- function(k) sprintf("%.0f", k)


#' Count With Its Unit
#'
#' @noRd
count_noun <- function(k, unit) {
  sprintf("%s %s%s", format_count(k), unit, if (k == 1L) "" else "s")
}


#' Fail on Offending Positions
#'
#' The `Found:` / `At:` tail shared by the element-wise steps: the first
#' offender, and the positions when the value has more than one element.
#'
#' @param path the full path for error messages.
#' @param message the failure message.
#' @param value the validated vector.
#' @param bad integer positions of the offending elements.
#' @param found what to show on the `Found:` line.
#'
#' @noRd
fail_values <- function(path, message, value, bad, found = value[bad[1L]]) {
  fail(path, message, found = found, at = if (length(value) > 1L) bad)
}


#' Absolute Path for Messages
#'
#' Normalizes `p` and anchors a relative path that does not exist at the
#' working directory, so a relative-path mix-up is visible in the message.
#'
#' @param p character vector of paths.
#'
#' @noRd
absolute_path <- function(p) {
  out <- normalizePath(p, winslash = "/", mustWork = FALSE)
  rel <- !grepl("^(/|~|[A-Za-z]:)", out)
  out[rel] <- file.path(normalizePath(getwd(), winslash = "/"),
                        sub("^\\./", "", out[rel]))
  drive <- grepl("^[a-z]:", out)
  out[drive] <- paste0(toupper(substr(out[drive], 1L, 1L)),
                       substring(out[drive], 2L))
  out
}


#' Build a Validation Step
#'
#' The single constructor for step lists, so every step carries the same four
#' fields.
#'
#' @param label human-readable description shown by `print()`.
#' @param fn check `function(value, name, ctx)` that calls `fail()`.
#' @param deps context names the step requires.
#' @param fields step parameters, exposed by `steps()`.
#' @param ... extra step attributes (`null_ok`, `collect`, and `dep_notes`,
#'   the `pkg::name` spellings from `formula_dep_notes()`).
#'
#' @noRd
new_step <- function(label, fn, deps = character(0L), fields = NULL, ...) {
  list(label = label, deps = deps, fields = fields, fn = fn, ...)
}


#' Null-coalescing operator
#'
#' @noRd
`%||%` <- function(x, y) if (is.null(x)) y else x
