test_that("require_not_null() accepts non-NULL values", {
  v <- restrict("x") |> require_not_null()
  expect_invisible(v(42))
  expect_invisible(v(""))
  expect_invisible(v(NA))
  expect_invisible(v(integer(0)))
})

test_that("require_not_null() rejects NULL", {
  v <- restrict("x") |> require_not_null()
  expect_error(v(NULL), "must not be NULL")
})

test_that("require_unique() accepts unique values", {
  v <- restrict("x") |> require_unique()
  expect_invisible(v(c(1, 2, 3)))
  expect_invisible(v(c("a", "b", "c")))
  expect_invisible(v(1L))
})

test_that("require_unique() rejects duplicates", {
  v <- restrict("x") |> require_unique()
  expect_error(v(c(1, 2, 1, 3, 2)), "must contain unique values")
  expect_error(v(c(1, 2, 1, 3, 2)), "At: 3, 5")
  expect_error(v(c("a", "b", "a")), "must contain unique values")
})

test_that("require_unique() shows Found: with duplicated values", {
  v <- restrict("x") |> require_unique()
  expect_error(v(c(1, 2, 1)), "Found:")
})

test_that("require_between() checks bounds", {
  v <- restrict("x") |> require_between(lower = 0, upper = 1)
  expect_invisible(v(0.5))
  expect_invisible(v(0))
  expect_invisible(v(1))
  expect_error(v(-0.1), "must be in \\[0, 1\\]")
  expect_error(v(-0.1), "Found: -0.1")
  expect_error(v(1.5), "must be in \\[0, 1\\]")
})

test_that("require_between() exclusive bounds", {
  v <- restrict("x") |>
    require_between(lower = 0, upper = 1,
                    exclusive_lower = TRUE, exclusive_upper = TRUE)
  expect_invisible(v(0.5))
  expect_error(v(0), "must be in \\(0, 1\\)")
  expect_error(v(1), "must be in \\(0, 1\\)")
})

test_that("require_between() shows At: for vectors", {
  v <- restrict("x") |> require_between(lower = 0, upper = 10)
  expect_error(v(c(5, -1, 3, -2)), "At: 2, 4")
})

test_that("require_one_of() checks set membership", {
  v <- restrict("method") |>
    require_character() |>
    require_one_of(c("euclidean", "manhattan", "cosine"))

  expect_invisible(v("euclidean"))
  expect_invisible(v("cosine"))
  expect_error(v("chebyshev"), 'must be one of.*"chebyshev"')
})

test_that("require_one_of() shows At: for vectors", {
  v <- restrict("x") |> require_one_of(c("a", "b", "c"))
  expect_error(v(c("a", "d", "b", "e")), "At: 2, 4")
})

test_that("require_positive() default (non-negative) allows zero", {
  v <- restrict("x") |> require_positive()
  expect_invisible(v(0))
  expect_invisible(v(5))
  expect_invisible(v(c(0, 1, 100)))
  expect_error(v(-1), "must be non-negative")
  expect_error(v(-1), "Found: -1")
})

test_that("require_positive(strict = TRUE) rejects zero", {
  v <- restrict("x") |> require_positive(strict = TRUE)
  expect_invisible(v(5))
  expect_error(v(0), "must be positive")
  expect_error(v(-1), "must be positive")
})

test_that("require_positive() shows At: for vectors", {
  v <- restrict("x") |> require_positive()
  expect_error(v(c(1, -2, 3, -4)), "At: 2, 4")
})

test_that("require_positive() omits At: for scalars", {
  v <- restrict("x") |> require_positive()
  err <- tryCatch(v(-1), error = conditionMessage)
  expect_false(grepl("At:", err))
})

test_that("require_negative() default (non-positive) allows zero", {
  v <- restrict("x") |> require_negative()
  expect_invisible(v(0))
  expect_invisible(v(-5))
  expect_invisible(v(c(0, -1, -100)))
  expect_error(v(1), "must be non-positive")
  expect_error(v(1), "Found: 1")
})

test_that("require_negative(strict = TRUE) rejects zero", {
  v <- restrict("x") |> require_negative(strict = TRUE)
  expect_invisible(v(-5))
  expect_error(v(0), "must be negative")
  expect_error(v(1), "must be negative")
})

test_that("require_negative() shows At: for vectors", {
  v <- restrict("x") |> require_negative()
  expect_error(v(c(-1, 2, -3, 4)), "At: 2, 4")
})

test_that("require_no_na() standalone check", {
  v <- restrict("x") |> require_no_na()
  expect_invisible(v(c(1, 2, 3)))
  expect_invisible(v(c("a", "b")))
  expect_error(v(c(1, NA, 3)), "must not contain NA")
  expect_error(v(c(1, NA, 3)), "At: 2")
})

test_that("require_no_na() with many NAs truncates At:", {
  v <- restrict("x") |> require_no_na()
  x <- rep(NA_real_, 10)
  expect_error(v(x), "and 5 more")
})

test_that("require_finite() standalone check", {
  v <- restrict("x") |> require_finite()
  expect_invisible(v(c(1, 2, 3)))
  expect_error(v(c(1, Inf, 3)), "must be finite")
  expect_error(v(c(1, Inf, 3)), "At: 2")
  # NA is not reported by require_finite (use require_no_na for that)
  expect_invisible(v(c(1, NA, 3)))
})

test_that("require_col() produces path-aware errors", {
  v <- restrict("newdata") |>
    require_df() |>
    require_col("x2", restrict("x2") |> require_numeric())

  expect_invisible(v(data.frame(x2 = c(1, 2, 3))))
  expect_error(
    v(data.frame(x2 = c("a", "b"))),
    "newdata\\$x2: must be numeric, got character"
  )
})

test_that("require_col() checks NA and finite", {
  v <- restrict("data") |>
    require_df() |>
    require_col("val", restrict("val") |> require_numeric(no_na = TRUE, finite = TRUE))

  expect_invisible(v(data.frame(val = c(1, 2, 3))))
  expect_error(v(data.frame(val = c(1, NA, 3))),
               "data\\$val: must not contain NA")
  expect_error(v(data.frame(val = c(1, Inf, 3))),
               "data\\$val: must be finite")
})

test_that("require_col() lifts character checks", {
  v <- restrict("df") |>
    require_df() |>
    require_col("name", restrict("name") |> require_character(no_na = TRUE))

  expect_invisible(v(data.frame(name = c("a", "b"))))
  expect_error(
    v(data.frame(name = c("a", NA))),
    "df\\$name: must not contain NA"
  )
})

test_that("require_col() lifts range checks", {
  v <- restrict("df") |>
    require_df() |>
    require_col("count", restrict("count") |> require_between(lower = 0))

  expect_invisible(v(data.frame(count = c(0, 5, 10))))
  expect_error(v(data.frame(count = c(5, -3, 10))),
               "df\\$count: must be in \\[0, Inf\\]")
  expect_error(v(data.frame(count = c(5, -3, 10))), "At: 2")
})

test_that("require_col() lifts set membership", {
  v <- restrict("df") |>
    require_df() |>
    require_col("status", restrict("status") |>
                  require_one_of(c("active", "inactive")))

  expect_invisible(v(data.frame(status = c("active", "inactive"))))
  expect_error(
    v(data.frame(status = c("active", "unknown"))),
    'df\\$status: must be one of'
  )
  expect_error(
    v(data.frame(status = c("active", "unknown"))),
    'At: 2'
  )
})

test_that("full schema validation works end-to-end", {
  require_newdata <- restrict("newdata") |>
    require_df() |>
    require_has_cols(c("x1", "x2")) |>
    require_col("x1", restrict("x1") |> require_numeric(no_na = TRUE, finite = TRUE)) |>
    require_col("x2", restrict("x2") |> require_numeric(no_na = TRUE, finite = TRUE)) |>
    require_nrow_min(1)

  good <- data.frame(x1 = c(1, 2, 3), x2 = c(4, 5, 6))
  expect_invisible(require_newdata(good))

  expect_error(require_newdata(42), "must be a data.frame")
  expect_error(require_newdata(data.frame(x1 = 1)), 'missing required column')
  expect_error(
    require_newdata(data.frame(x1 = "a", x2 = 1)),
    "newdata\\$x1: must be numeric"
  )
})

test_that("dependent validation end-to-end", {
  require_pred <- restrict("pred") |>
    require_numeric(no_na = TRUE, finite = TRUE) |>
    require_length_matches(~ nrow(newdata))

  newdata <- data.frame(x1 = 1:5, x2 = 6:10)
  expect_invisible(require_pred(1:5, newdata = newdata))
  expect_error(require_pred(1:3, newdata = newdata), "Found: length 3")
})

# ---- Regression: value checks reject non-numeric input (#2) ----

test_that("require_between() rejects non-numeric input with a type error", {
  v <- restrict("x") |> require_between(lower = 0, upper = 10)
  expect_error(v("abc"), "must be numeric, got character")
  expect_error(v(factor("a")), "must be numeric, got factor")
})

test_that("require_positive() rejects non-numeric input (no silent pass)", {
  v_strict <- restrict("x") |> require_positive(strict = TRUE)
  expect_error(v_strict("a"), "must be numeric, got character")

  v <- restrict("x") |> require_positive()
  expect_error(v(factor("a")), "must be numeric, got factor")
})

test_that("require_negative() rejects non-numeric input", {
  v <- restrict("x") |> require_negative()
  expect_error(v("a"), "must be numeric, got character")
})

test_that("require_col() with a range validator rejects a non-numeric column", {
  v <- restrict("df") |> require_df() |>
    require_col("g", restrict("g") |> require_between(lower = 0))
  expect_error(v(data.frame(g = c("a", "b"))),
               "df\\$g: must be numeric, got character")
})

# ---- Regression: consistent NA handling across value checks (#4) ----

test_that("value checks skip NA (require_no_na owns NA rejection)", {
  expect_invisible((restrict("x") |> require_between(0, 10))(c(5, NA)))
  expect_invisible((restrict("x") |> require_positive())(c(1, NA)))
  expect_invisible((restrict("x") |> require_negative())(c(-1, NA)))
  expect_invisible((restrict("x") |> require_one_of(c("a", "b")))(c("a", NA)))
})

test_that("require_col() with set membership skips NA in a column", {
  v <- restrict("df") |>
    require_df() |>
    require_col("status", restrict("status") |>
                  require_one_of(c("active", "inactive")))
  expect_invisible(v(data.frame(status = c("active", NA))))
})

# ---- Regression: column checks guard non-data.frame input (#3) ----

test_that("require_col() gives a path-aware error on non-data.frame input", {
  v <- restrict("m") |>
    require_col("x2", restrict("x2") |> require_numeric())
  expect_error(v(matrix(1:4, 2)),
               'm: must be a data.frame to check column "x2", got matrix')
  expect_error(v(1:4), 'm: must be a data.frame to check column "x2"')
})


test_that("require_finite fails with a validation error on non-atomic input", {
  v <- restrict("x") |> require_finite()
  expect_error(v(list(1, 2)), "x: must be an atomic vector, got list",
               class = "restrictR_failure")
  expect_error(v(data.frame(a = 1)), class = "restrictR_failure")
  expect_error(v(mean), class = "restrictR_failure")
  expect_silent(v(NULL))
  expect_silent(v(c(1, NA)))

  nv <- restrict("x") |> require_numeric() |> require_finite()
  expect_identical(validation_errors(nv, list(1)),
                   "x: must be numeric, got list")
})


test_that("require_unique() fails as a validation error on non-vector input", {
  v <- restrict("x") |> require_unique()
  expect_error(v(mean), class = "restrictR_failure")
  expect_error(v(mean), "x: must be a vector to check uniqueness, got function")
  expect_error(v(globalenv()), class = "restrictR_failure")
  expect_error(v(~ a), class = "restrictR_failure")
  expect_error(v(quote(f(a))), class = "restrictR_failure")
  expect_false(is_valid(v, mean))
})

test_that("require_unique() keeps accepting lists and checks data.frame rows", {
  v <- restrict("x") |> require_unique()
  expect_silent(v(list(1, "a", 2)))
  expect_error(v(list(1, "a", 1)), class = "restrictR_failure")
  expect_silent(v(NULL))
  expect_silent(v(data.frame(a = 1:2, b = c("u", "u"))))
  expect_error(v(data.frame(a = c(1, 1, 2), b = c("u", "u", "u"))),
               "1 duplicated row")
})

test_that("require_one_of() fails as a validation error on non-vector input", {
  v <- restrict("x") |> require_one_of(c("a", "b"))
  expect_error(v(mean), class = "restrictR_failure")
  expect_error(v(mean), "must be a vector to check allowed values, got function")
  expect_error(v(globalenv()), class = "restrictR_failure")
  expect_error(v(data.frame(a = "a")), class = "restrictR_failure")
  expect_error(v(data.frame(a = "a")), "got data.frame")
  expect_silent(v(list("a", "b")))
  expect_error(v(list("a", "z")), class = "restrictR_failure")
})

test_that("require_no_na() fails on input without elements instead of passing", {
  v <- restrict("x") |> require_no_na()
  for (bad in list(mean, globalenv(), quote(a), quote(f(a)), ~ a)) {
    expect_no_warning(expect_error(v(bad), class = "restrictR_failure"))
  }
  expect_error(v(mean), "x: must be a vector to check for NA, got function")
  expect_silent(v(list(1, "a")))
  expect_error(v(list(1, NA)), "must not contain NA")
  expect_silent(v(data.frame(a = 1:2)))
  expect_error(v(data.frame(a = c(1, NA))), "must not contain NA")
  expect_silent(v(NULL))
})

test_that("vector steps accept an S4 class that has the methods they use", {
  setClass("restrictR_ids", representation(v = "numeric"),
           where = environment())
  on.exit(removeClass("restrictR_ids", where = environment()), add = TRUE)
  ids <- function(v) new("restrictR_ids", v = v)
  no_na <- restrict("x") |> require_no_na()
  uniq <- restrict("x") |> require_unique()

  expect_no_warning(expect_error(no_na(ids(1)), class = "restrictR_failure"))
  expect_error(uniq(ids(1)), "must be a vector to check uniqueness")

  registerS3method("is.na", "restrictR_ids", function(x) is.na(x@v),
                   envir = baseenv())
  registerS3method("duplicated", "restrictR_ids",
                   function(x, ...) duplicated(x@v), envir = baseenv())
  expect_silent(no_na(ids(1:2)))
  expect_error(no_na(ids(c(1, NA))), "must not contain NA")
  expect_silent(uniq(ids(1:2)))
})

test_that("require_unique() compares the elements of an expression vector", {
  v <- restrict("x") |> require_unique()
  expect_silent(v(expression(a, b)))
  expect_error(v(expression(a, a)), "must contain unique values")
})

test_that("require_unique() reports duplicated matrix rows", {
  v <- restrict("x") |> require_unique()
  expect_silent(v(matrix(c(1, 2, 1, 3), 2)))
  expect_error(v(matrix(c(5, 1, 1, 6, 2, 2), 3)),
               "Found: 1 duplicated row\n  At: 3", fixed = TRUE)
})
