# Regression tests for a bug in which `gf_*(inherit = FALSE)` was silently
# ignored by any `gf_*()` function built with an explicit
# `layer_fun = quo(ggplot2::geom_*)` (rather than the default
# `ggplot2::layer()`). `build_layer_args()` assembled two different
# argument lists depending on whether `layer_fun` had a `params` formal,
# and the non-`layer()` branch omitted `inherit.aes` entirely -- an
# assumption inherited from `geom_abline()`/`geom_hline()`/`geom_vline()`,
# which historically did not accept it. `gf_violin()` later adopted
# `layer_fun = quo(ggplot2::geom_violin)` (to get correct `quantile_gp`
# handling) and so fell into that branch, losing `inherit = FALSE`.
#
# `inherit.aes` is now forwarded whenever `layer_fun` declares it. The
# abline family is unaffected: those geoms default to
# `inherit.aes = FALSE`, and the matching `gf_*()` functions are built
# with `layer_factory(inherit.aes = FALSE)`, so the forwarded value
# agrees with the geom's own default.

test_that("gf_violin() honors inherit = FALSE (layer_fun = geom_violin)", {
  p <- gf_point(mpg ~ factor(cyl), data = mtcars) |>
    gf_violin(hp ~ factor(gear), data = mtcars, inherit = FALSE)

  expect_false(p$layers[[2]]$inherit.aes)
})

test_that("gf_violin() still inherits aesthetics by default", {
  p <- gf_point(mpg ~ factor(cyl), data = mtcars) |>
    gf_violin(hp ~ factor(gear), data = mtcars)

  expect_true(p$layers[[2]]$inherit.aes)
})

test_that("the ggplot2::layer() path (e.g. gf_boxplot()) is unchanged", {
  p <- gf_point(mpg ~ factor(cyl), data = mtcars) |>
    gf_boxplot(hp ~ factor(gear), data = mtcars, inherit = FALSE)

  expect_false(p$layers[[2]]$inherit.aes)
})

test_that("gf_*_interactive() honors inherit = FALSE", {
  skip_if_not_installed("ggiraph")

  # Interactive layers go through `layer_interactive()` rather than
  # `ggplot2::layer()`; it declares `inherit.aes` so that
  # `build_layer_args()` forwards it on to ggiraph's `...`-passthrough
  # `geom_*_interactive()` wrappers.
  p <- gf_point(mpg ~ wt, data = mtcars) |>
    gf_point_interactive(
      hp ~ disp,
      data = mtcars,
      tooltip = ~hp,
      inherit = FALSE
    )

  expect_false(p$layers[[2]]$inherit.aes)
})

test_that("gf_*_interactive() still inherits aesthetics by default", {
  skip_if_not_installed("ggiraph")

  p <- gf_point(mpg ~ wt, data = mtcars) |>
    gf_point_interactive(hp ~ disp, data = mtcars, tooltip = ~hp)

  expect_true(p$layers[[2]]$inherit.aes)
})

test_that("gf_hline_interactive() keeps inherit.aes = FALSE by default", {
  skip_if_not_installed("ggiraph")

  # Built from gf_hline()'s spec, so `inherit` defaults to FALSE, matching
  # geom_hline()'s own default.
  p <- gf_point(mpg ~ wt, data = mtcars) |>
    gf_hline_interactive(yintercept = 20, tooltip = "cutoff")

  expect_false(p$layers[[2]]$inherit.aes)
})

test_that("a range of interactive layers still build", {
  skip_if_not_installed("ggiraph")

  # `layer_interactive()` forwards an explicit `inherit.aes` to every
  # interactive layer now, so check a spread of geoms/stats/positions
  # rather than just gf_point_interactive().
  expect_no_error(
    gf_boxplot_interactive(mpg ~ factor(cyl), data = mtcars, tooltip = ~mpg)
  )
  expect_no_error(
    gf_violin_interactive(mpg ~ factor(cyl), data = mtcars, tooltip = ~mpg)
  )
  expect_no_error(
    gf_jitter_interactive(
      mpg ~ factor(cyl),
      data = mtcars,
      tooltip = ~mpg,
      width = 0.2
    )
  )
  expect_no_error(
    gf_histogram_interactive(~mpg, data = mtcars, tooltip = ~ after_stat(count))
  )
  expect_no_error(
    gf_line_interactive(mpg ~ wt, data = mtcars, tooltip = ~mpg)
  )
  expect_no_error(
    gf_smooth_interactive(mpg ~ wt, data = mtcars, tooltip = ~mpg)
  )
  expect_no_error(
    gf_text_interactive(
      mpg ~ wt,
      label = ~ rownames(mtcars),
      data = mtcars,
      tooltip = ~mpg
    )
  )
  expect_no_error(
    gf_point(mpg ~ wt, data = mtcars) |>
      gf_abline_interactive(slope = 0, intercept = 20, tooltip = "flat")
  )
})

test_that("gf_abline() and friends keep inherit.aes = FALSE by default", {
  # These are built with `layer_factory(inherit.aes = FALSE)` to match
  # `geom_abline()`'s own default; forwarding `inherit.aes` by signature
  # must not flip that to TRUE.
  expect_false(ggformula_spec(gf_abline)$inherit.aes)
  expect_false(ggformula_spec(gf_hline)$inherit.aes)
  expect_false(ggformula_spec(gf_vline)$inherit.aes)

  p <- gf_point(mpg ~ wt, data = mtcars) |>
    gf_hline(yintercept = 20)
  expect_false(p$layers[[2]]$inherit.aes)

  p2 <- gf_point(mpg ~ wt, data = mtcars) |>
    gf_abline(slope = 0, intercept = 20)
  expect_false(p2$layers[[2]]$inherit.aes)
})

test_that("gf_fitdistr() documents ..., inherit, and non-normal examples", {
  rd_file <- file.path("..", "..", "man", "gf_fitdistr.Rd")
  rd <- if (file.exists(rd_file)) {
    tools::parse_Rd(rd_file)
  } else {
    tools::Rd_db("ggformula")[["gf_fitdistr.Rd"]]
  }
  skip_if(is.null(rd), "gf_fitdistr Rd documentation is not available")

  rd_section <- function(tag) {
    matches <- Filter(function(x) identical(attr(x, "Rd_tag"), tag), rd)
    if (length(matches) == 0L) NULL else matches[[1L]]
  }
  arg_item_text <- function(args_sec, name) {
    items <- Filter(
      function(x) {
        identical(attr(x, "Rd_tag"), "\\item") &&
          length(x) >= 2L &&
          identical(paste(unlist(x[[1L]]), collapse = ""), name)
      },
      args_sec
    )
    if (length(items) == 0L) "" else paste(as.character(items[[1L]][[2L]]), collapse = "")
  }

  args_sec <- rd_section("\\arguments")
  dots_text <- arg_item_text(args_sec, "...")
  inherit_text <- arg_item_text(args_sec, "inherit")
  examples_text <- paste(as.character(rd_section("\\examples")), collapse = "")

  expect_match(dots_text, "xlim")
  expect_match(dots_text, "args")
  expect_match(dots_text, "fit_distr_fun")
  expect_match(inherit_text, "FALSE")
  expect_match(inherit_text, "after_stat")
  expect_match(examples_text, '"dexp"')
  expect_match(examples_text, '"dt"')
  expect_match(examples_text, "xlim")
})

test_that("gf_fitdistr() inherit behavior and ... stat parameters work as documented", {
  p_default <- gf_dhistogram(
    ~mpg,
    data = mtcars,
    fill = ~ factor(cyl),
    bins = 10
  ) |>
    gf_fitdistr()
  expect_false(p_default$layers[[2]]$inherit.aes)
  expect_equal(names(p_default$layers[[2]]$mapping), "x")
  built_default <- ggplot2::ggplot_build(p_default)
  expect_equal(length(unique(built_default$data[[2]]$group)), 1L)

  p_grouped <- gf_dhistogram(
    ~mpg,
    data = mtcars,
    fill = ~ factor(cyl),
    bins = 10
  ) |>
    gf_fitdistr(color = ~ factor(cyl))
  built_grouped <- ggplot2::ggplot_build(p_grouped)
  expect_equal(length(unique(built_grouped$data[[2]]$group)), 3L)

  p_gamma <- gf_dhistogram(~mpg, data = mtcars, bins = 10) |>
    gf_fitdistr(
      dist = "dgamma",
      args = list(lower = c(0.01, 0.01)),
      xlim = c(12, 32),
      n = 50
    )
  built_gamma <- ggplot2::ggplot_build(p_gamma)
  expect_equal(nrow(built_gamma$data[[2]]), 50L)
  expect_equal(range(built_gamma$data[[2]]$x), c(12, 32))
})
