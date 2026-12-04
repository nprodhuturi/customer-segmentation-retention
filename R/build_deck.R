# =============================================================================
# Builds deck.html: an animated, self-contained presentation of the $1M plan.
# Run from the project root:  source("R/build_deck.R")
# Uses the objects created by R/analysis.R (sourced automatically if needed).
# No internet or external JavaScript required to view the result.
# =============================================================================

if (!exists("budget_table")) source("R/analysis.R")
suppressPackageStartupMessages({ library(jsonlite); library(htmltools) })

# ---- Helpers -----------------------------------------------------------------
esc  <- function(x) htmlEscape(as.character(x))
dol  <- function(x) scales::dollar(x, accuracy = 1)
dolk <- function(x) ifelse(abs(x) >= 1e6, paste0("$", formatC(x / 1e6, format = "f", digits = 1), "M"),
                    ifelse(abs(x) >= 1e3, paste0("$", round(x / 1e3, ifelse(abs(x) < 1e4, 1, 0)), "K"), paste0("$", round(x))))
pct  <- function(x, d = 0) scales::percent(x, accuracy = 10^-d)
num  <- function(x) scales::comma(x)
fill <- function(template, ...) {               # replace {{key}} placeholders
  v <- list(...)
  for (k in names(v)) template <- gsub(paste0("{{", k, "}}"), v[[k]], template, fixed = TRUE)
  template
}

# Campaign palette, assigned by segment type (falls back in order)
campaign <- c("Core Loyal" = "#2747D8", "Deal-Driven Growth" = "#F2B134",
              "Light / Top-Up" = "#E86A92", "At-Risk / Fading" = "#1F7A5A")
spare <- c("#2747D8", "#F2B134", "#E86A92", "#1F7A5A", "#7A5CC7", "#8C6D3F")
base_of <- function(s) sub(" [0-9]+$", "", s)
seg_names <- levels(cust$segment)
deck_col <- setNames(ifelse(base_of(seg_names) %in% names(campaign), campaign[base_of(seg_names)],
                            spare[seq_along(seg_names)]), seg_names)
ink_on <- function(hex) ifelse(hex %in% c("#F2B134", "#E86A92"), "#241433", "#FFFFFF")

bt <- budget_table %>%
  mutate(segment = as.character(segment), col = deck_col[segment],
         cust_share = n / sum(n), risk = 1 - p_return) %>%
  arrange(desc(allocation))
prof <- profile %>% mutate(segment = as.character(segment))
N <- nrow(cust)
ret <- data_summary$retention_rate
auc_final <- as.numeric(pROC::auc(roc_final))
sc <- strategy_compare %>% mutate(strategy = as.character(strategy))
prof_of <- function(s) sc$incremental_profit[sc$strategy == s]
rec_p <- prof_of("Recommended (optimized)"); eq_p <- prof_of("Equal split"); chase_p <- prof_of("Chase highest return prob.")
lift_vs_eq <- rec_p / eq_p - 1

evidence <- c(
  "Core Loyal"         = "They already do most of their shopping with us: the highest spend, the most trips, the widest baskets.",
  "Deal-Driven Growth" = "Mid-value shoppers who use coupons and discounts more than anyone, and have answered past campaigns.",
  "Light / Top-Up"     = "Small, quick baskets. Their main shop probably happens somewhere else.",
  "At-Risk / Fading"   = "Their visits have thinned out through the summer. Most did not come back in the fourth quarter."
)
evidence_for <- function(s) { e <- evidence[base_of(s)]; ifelse(is.na(e), "A distinct pattern of shopping behavior.", e) }

# ---- Slide: cover --------------------------------------------------------------
tiles_blank <- paste0(sprintf('<i style="--i:%d"></i>', 0:99), collapse = "")
s_cover <- fill('
<section class="slide dark cover" data-label="Cover">
  <div class="cover-type">
    <p class="kicker">Customer segmentation, retention and budget allocation</p>
    <h1>Where the next <span class="nobr">$1,000,000</span> should go</h1>
    <p class="lede">{{N}} households, nine months of receipts, and one question: which customers will marketing actually move?</p>
    <p class="byline">Nithya Prodhuturi &nbsp;&nbsp; {{date}}</p>
  </div>
  <div class="tiles blank" aria-hidden="true">{{tiles}}</div>
  <p class="hint">Use the arrow keys or scroll</p>
</section>', N = num(N), date = format(Sys.Date(), "%B %Y"), tiles = tiles_blank)

# ---- Slide: almost everyone comes back -----------------------------------------
s_return <- fill('
<section class="slide paper" data-label="Return">
  <div class="split">
    <div>
      <p class="kicker">The starting point</p>
      <h2>Almost everyone comes back anyway.</h2>
      <p class="body">{{ret_n}} of {{N}} households bought again between October and December. If the goal were simply &ldquo;get people to return,&rdquo; most of the budget would pay for trips that were going to happen.</p>
      <p class="body strong">So the real question is narrower: whose behavior can a dollar of marketing change?</p>
    </div>
    <div class="giant-stat">
      <div class="giant">{{ret}}</div>
      <div class="propbar"><b style="--w:{{retw}}%"></b></div>
      <p class="cap">returned in the holdout quarter</p>
    </div>
  </div>
</section>', ret_n = num(sum(cust$retained)), N = num(N), ret = pct(ret), retw = round(100 * ret, 1))

# ---- Slide: four kinds of customer (value x risk) ------------------------------
W <- 720; H <- 470; ml <- 70; mr <- 24; mt <- 20; mb <- 60; pad <- 50
xmax <- max(0.05, max(bt$risk) * 1.25)
xs <- function(r) ml + pad + sqrt(r / xmax) * (W - ml - mr - pad)
ylo <- log10(min(bt$annual_value) / 1.9); yhi <- log10(max(bt$annual_value) * 1.9)
ys <- function(v) mt + (yhi - log10(v)) / (yhi - ylo) * (H - mt - mb)
rad <- 16 + 30 * sqrt(bt$n / max(bt$n))
xt <- pretty(c(0, xmax), 4); xt <- xt[xt <= xmax]
yt <- c(100, 250, 500, 1000, 2500, 5000, 10000, 25000); yt <- yt[log10(yt) > ylo & log10(yt) < yhi]
xd <- xs(1 - mean(cust$p_return)); yd <- ys(mean(cust$annual_value))
lab_right <- xs(bt$risk) < W - 230
matrix_svg <- paste0(
  sprintf('<svg class="matrix" viewBox="0 0 %d %d" role="img" aria-label="Segments by churn risk and annual spend">', W, H),
  sprintf('<line x1="%.1f" x2="%.1f" y1="%d" y2="%d" class="rule"/>', xd, xd, mt, H - mb),
  sprintf('<line x1="%d" x2="%d" y1="%.1f" y2="%.1f" class="rule"/>', ml, W - mr, yd, yd),
  sprintf('<text x="%d" y="%d" class="q">Valuable and staying</text>', ml + 8, mt + 14),
  sprintf('<text x="%d" y="%d" class="q" text-anchor="end">Valuable and slipping</text>', W - mr - 4, mt + 14),
  sprintf('<text x="%d" y="%d" class="q">Smaller and staying</text>', ml + 8, H - mb - 8),
  sprintf('<text x="%d" y="%d" class="q" text-anchor="end">Smaller and slipping</text>', W - mr - 4, H - mb - 8),
  paste0(sprintf('<text x="%.1f" y="%d" class="tick" text-anchor="middle">%s</text>', xs(xt), H - mb + 20, pct(xt)), collapse = ""),
  paste0(sprintf('<text x="%d" y="%.1f" class="tick" text-anchor="end">%s</text>', ml - 10, ys(yt) + 4, dolk(yt)), collapse = ""),
  sprintf('<text x="%.1f" y="%d" class="axis" text-anchor="middle">Chance of not returning</text>', (ml + W - mr) / 2, H - 14),
  sprintf('<text transform="translate(18,%.1f) rotate(-90)" class="axis" text-anchor="middle">Annual spend per household</text>', (mt + H - mb) / 2),
  paste0(sprintf('<g class="bub" style="--d:%dms"><circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"><title>%s: %s households</title></circle></g>',
                 seq_along(rad) * 140, xs(bt$risk), ys(bt$annual_value), rad, bt$col, esc(bt$segment), num(bt$n)), collapse = ""),
  paste0(sprintf('<text x="%.1f" y="%.1f" class="blab" text-anchor="%s">%s</text><text x="%.1f" y="%.1f" class="bsub" text-anchor="%s">%s households, %s a year</text>',
                 xs(bt$risk) + ifelse(lab_right, rad + 10, -(rad + 10)), ys(bt$annual_value) - 2, ifelse(lab_right, "start", "end"), esc(bt$segment),
                 xs(bt$risk) + ifelse(lab_right, rad + 10, -(rad + 10)), ys(bt$annual_value) + 15, ifelse(lab_right, "start", "end"),
                 num(bt$n), dolk(bt$annual_value)), collapse = ""),
  '</svg>')
s_matrix <- fill('
<section class="slide paper" data-label="Segments">
  <div class="split wide-right">
    <div>
      <p class="kicker">Who our customers are</p>
      <h2>Four kinds of customer, sorted by what they are worth and whether they are leaving.</h2>
      <p class="body">Twelve shopping behaviors (how much, how often, how broadly, how deal-driven, and whether spending is fading) were compressed with principal components, then grouped with k-means into {{K}} segments.</p>
      <p class="note">Circle size shows how many households are in each segment.</p>
    </div>
    <div>{{svg}}</div>
  </div>
</section>', K = K, svg = matrix_svg)

# ---- Slide: portraits ---------------------------------------------------------
portrait <- function(i) {
  b <- bt[i, ]; p <- prof[prof$segment == b$segment, ]
  fill('
  <article class="portrait" style="--c:{{col}};--on:{{on}}">
    <header><h3>{{name}}</h3><p>{{share}} of households</p></header>
    <p class="ev">{{ev}}</p>
    <dl>
      <div><dt>Median spend, 9 months</dt><dd>{{spend}}</dd></div>
      <div><dt>Median trips</dt><dd>{{trips}}</dd></div>
      <div><dt>Days since last trip</dt><dd>{{rec}}</dd></div>
      <div><dt>Discount share of basket</dt><dd>{{disc}}</dd></div>
      <div><dt>Came back in Q4</dt><dd>{{ret}}</dd></div>
    </dl>
    <p class="act"><span>What they get</span>{{act}}</p>
  </article>', col = b$col, on = ink_on(b$col), name = esc(b$segment), share = pct(b$cust_share),
       ev = esc(evidence_for(b$segment)), spend = dol(p$monetary), trips = round(p$frequency),
       rec = round(p$recency), disc = pct(p$discount_rate, 1), ret = pct(p$return_rate), act = esc(b$action))
}
s_portraits <- fill('
<section class="slide paper" data-label="Portraits">
  <p class="kicker">The segments up close</p>
  <h2 class="narrow">Each group gets a different job, because each one behaves differently.</h2>
  <div class="portraits">{{cards}}</div>
</section>', cards = paste0(map_chr(seq_len(nrow(bt)), portrait), collapse = ""))

# ---- Slide: we can see who is leaving (gains) ---------------------------------
g <- gains %>% slice(unique(round(seq(1, n(), length.out = 120))))
GW <- 560; GH <- 380; gl <- 56; gr <- 16; gt <- 16; gb <- 48
gx <- function(v) gl + v * (GW - gl - gr); gy <- function(v) gt + (1 - v) * (GH - gt - gb)
gpath <- paste0("M", gx(0), ",", gy(0), paste0("L", sprintf("%.1f,%.1f", gx(g$pct_customers), gy(g$pct_churners)), collapse = ""))
gains_svg <- paste0(
  sprintf('<svg class="gains" viewBox="0 0 %d %d" role="img" aria-label="Gains chart">', GW, GH),
  paste0(sprintf('<line x1="%d" x2="%d" y1="%.1f" y2="%.1f" class="grid"/>', gl, GW - gr, gy(c(.25, .5, .75, 1)), gy(c(.25, .5, .75, 1))), collapse = ""),
  paste0(sprintf('<text x="%d" y="%.1f" class="tick" text-anchor="end">%s</text>', gl - 8, gy(c(0, .5, 1)) + 4, c("0%", "50%", "100%")), collapse = ""),
  paste0(sprintf('<text x="%.1f" y="%d" class="tick" text-anchor="middle">%s</text>', gx(c(0, .2, .5, 1)), GH - gb + 20, c("0%", "20%", "50%", "100%")), collapse = ""),
  sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" class="diag"/>', gx(0), gy(0), gx(1), gy(1)),
  sprintf('<path d="%s" class="curve" pathLength="1"/>', gpath),
  sprintf('<line x1="%.1f" x2="%.1f" y1="%.1f" y2="%.1f" class="mark"/>', gx(.2), gx(.2), gy(0), gy(gain_at_20)),
  sprintf('<circle cx="%.1f" cy="%.1f" r="6" class="dot"/>', gx(.2), gy(gain_at_20)),
  sprintf('<text x="%.1f" y="%d" class="axis" text-anchor="middle">Share of households contacted, least likely to return first</text>', (gl + GW - gr) / 2, GH - 8),
  '</svg>')
s_model <- fill('
<section class="slide paper" data-label="Model">
  <div class="split">
    <div>
      <p class="kicker">Predicting return</p>
      <h2>We can see who is about to leave.</h2>
      <p class="body">A logistic regression trained on January&ndash;September behavior predicts who buys again in Q4. On households it never saw, it ranks them with an AUC of {{auc}}.</p>
      <p class="body strong">Contacting just the {{twenty}} it rates least likely to return reaches {{gain}} of everyone who actually left.</p>
      <p class="note">Strongest signals: days since the last trip, how often they shop, and whether spending fell over the summer.</p>
    </div>
    <div>{{svg}}<p class="cap">The red line is the model; the dashed line is contacting people at random.</p></div>
  </div>
</section>', auc = sprintf("%.2f", auc_final), twenty = "20%", gain = pct(gain_at_20), svg = gains_svg)

# ---- Slide: the plan (tiles fill in) ------------------------------------------
wc <- { raw <- bt$pct_budget * 100; base <- floor(raw); ex <- 100 - sum(base)
        if (ex > 0) { o <- order(raw - base, decreasing = TRUE)[seq_len(ex)]; base[o] <- base[o] + 1 }; base }
tile_cols <- rep(bt$col, wc)
tiles_plan <- paste0(sprintf('<i style="--i:%d;--c:%s"></i>', seq_along(tile_cols) - 1, tile_cols), collapse = "")
plan_rows <- paste0(sprintf('
  <li style="--c:%s"><span class="sw"></span><span class="nm">%s</span><span class="amt">%s</span><span class="pc">%s</span><span class="ph">%s per household</span></li>',
  bt$col, esc(bt$segment), dol(bt$allocation), pct(bt$pct_budget), dol(bt$spend_per_customer)), collapse = "")
s_plan <- fill('
<section class="slide dark plan" data-label="Plan">
  <div class="split">
    <div>
      <p class="kicker">The recommendation</p>
      <h2>The largest share goes to {{top}}.</h2>
      <p class="body">Each $5,000 went to whichever segment would gain the most from it next, with a floor of {{floor}} so no group is dropped. The most valuable customers are protected with recognition rather than discounts.</p>
      <ul class="planlist">{{rows}}</ul>
    </div>
    <div class="tiles filled" aria-label="Budget as 100 tiles of $10,000">{{tiles}}<p class="cap">Each tile is $10,000.</p></div>
  </div>
</section>', top = esc(bt$segment[1]), floor = pct(FLOOR_PCT), rows = plan_rows, tiles = tiles_plan)

# ---- Slide: why not split it evenly --------------------------------------------
sc2 <- sc %>% arrange(desc(incremental_profit))
names_map <- c("Recommended (optimized)" = "Our plan", "Equal split" = "Split evenly",
               "Proportional to size" = "Split by headcount", "Chase highest return prob." = "Chase likely returners")
bars <- paste0(sprintf('
  <div class="sbar%s"><span class="lbl">%s</span><span class="trk"><b style="--w:%.1f%%"></b></span><span class="val">%s</span></div>',
  ifelse(sc2$strategy == "Recommended (optimized)", " ours", ""), names_map[sc2$strategy],
  100 * sc2$incremental_profit / max(sc2$incremental_profit), dolk(sc2$incremental_profit)), collapse = "")
why_head <- if (lift_vs_eq >= 0.03) "Targeting beats spreading the money evenly." else "The order matters more than the margin."
why_body <- if (lift_vs_eq >= 0.03) {
  sprintf("Under our assumptions the plan earns %s more modeled profit than an even split.", pct(lift_vs_eq))
} else {
  sprintf("Under our assumptions the plan beats an even split by only %s, so the gain is modest. The clearer lesson is the bottom bar: chasing the customers most likely to return earns %s less than our plan, because they would have come back anyway.", pct(lift_vs_eq, 1), pct(1 - chase_p / rec_p))
}
s_why <- fill('
<section class="slide paper" data-label="Alternatives">
  <div class="split">
    <div>
      <p class="kicker">Alternatives we rejected</p>
      <h2>{{head}}</h2>
      <p class="body">{{body}}</p>
      <p class="note">Bars show modeled incremental gross profit from the same $1M.</p>
    </div>
    <div class="sbars">{{bars}}</div>
  </div>
</section>', head = why_head, body = why_body, bars = bars)

# ---- Slide: robustness ---------------------------------------------------------
mcs <- mc_summary %>% mutate(segment = as.character(segment)) %>%
  left_join(bt %>% select(segment, pct_budget, col), by = "segment") %>% arrange(desc(pct_budget))
xmaxr <- max(mcs$p90, mcs$pct_budget) * 1.15
rng <- paste0(sprintf('
  <div class="rrow" style="--c:%s"><span class="lbl">%s</span><span class="rtrk"><b style="left:%.1f%%;width:%.1f%%"></b><em style="left:%.1f%%"></em></span><span class="val">%s&ndash;%s</span></div>',
  mcs$col, esc(mcs$segment), 100 * mcs$p10 / xmaxr, 100 * (mcs$p90 - mcs$p10) / xmaxr, 100 * mcs$pct_budget / xmaxr,
  pct(mcs$p10), pct(mcs$p90)), collapse = "")
s_robust <- fill('
<section class="slide paper" data-label="Robustness">
  <div class="split">
    <div>
      <p class="kicker">Stress test</p>
      <h2>Even if our guesses are wrong, the order holds.</h2>
      <p class="body">The budget model needs numbers nobody knows yet: how many leavers a campaign can save, how far spend can grow, how fast returns fade. We re-ran the plan under 300 random combinations of them.</p>
      <p class="note">Each band is the range of the best share across those runs (10th to 90th percentile). The white mark is our recommendation.</p>
    </div>
    <div class="ranges">{{rows}}</div>
  </div>
</section>', rows = rng)

# ---- Slide: simulator ----------------------------------------------------------
round5k <- function(x) { r <- round(x / 5000) * 5000; r[which.max(r)] <- r[which.max(r)] + (BUDGET - sum(r)); r }
ord <- match(bt$segment, as.character(seg_econ$segment))
sim <- list(
  budget = BUDGET,
  segments = map(seq_len(nrow(bt)), function(i) {
    j <- ord[i]
    list(name = bt$segment[i], color = unname(bt$col[i]), n = seg_econ$n[j],
         U = seg_U(seg_econ, ASSUMP)[j], margin = ASSUMP$margin, h = ASSUMP$half_sat)
  }),
  presets = list(
    "Our plan"               = strategies[["Recommended (optimized)"]][ord],
    "Split evenly"           = round5k(strategies[["Equal split"]])[ord],
    "Split by headcount"     = round5k(strategies[["Proportional to size"]])[ord],
    "Chase likely returners" = round5k(strategies[["Chase highest return prob."]])[ord]
  )
)
s_sim <- '
<section class="slide paper" data-label="Simulator">
  <div class="split">
    <div>
      <p class="kicker">Try it</p>
      <h2>Move the money yourself.</h2>
      <p class="body">Start from any strategy and drag. The total stays at $1M; the other segments rebalance as you go. Each curve flattens because the hundredth dollar spent on a group does less than the first.</p>
      <div class="presets" id="presets" role="group" aria-label="Starting strategy"></div>
      <div id="sliders"></div>
    </div>
    <div>
      <div class="readout">
        <div><span>Modeled incremental profit</span><b id="r-profit"></b></div>
        <div><span>Compared with our plan</span><b id="r-delta"></b></div>
      </div>
      <div id="curves"></div>
    </div>
  </div>
</section>'

# ---- Slide: how we will know ---------------------------------------------------
ex <- experiment %>% mutate(segment = as.character(segment)) %>%
  left_join(bt %>% select(segment, col), by = "segment") %>% arrange(match(segment, bt$segment))
exrows <- paste0(sprintf('
  <div class="xrow" style="--c:%s"><span class="lbl">%s</span><span class="xbar"><b></b><i></i></span><span class="val">detects a %s lift</span></div>',
  ex$col, esc(ex$segment), pct(ex$mde_pct)), collapse = "")
s_test <- fill('
<section class="slide paper" data-label="Experiment">
  <div class="split">
    <div>
      <p class="kicker">Proving it worked</p>
      <h2>One in five customers in every segment gets nothing.</h2>
      <p class="body">That randomly chosen holdout is the comparison. After one quarter, the difference in spend between contacted and held-out households is what the campaign caused, and ROI is that difference against the cost.</p>
      <p class="note">Right: the smallest lift each segment&rsquo;s test could reliably detect (80% power). Segments that show no lift lose budget next quarter.</p>
    </div>
    <div class="xrows"><div class="xkey"><span><b></b>Contacted, 80%</span><span><i></i>Held out, 20%</span></div>{{rows}}</div>
  </div>
</section>', rows = exrows)

# ---- Slide: decisions ----------------------------------------------------------
s_close <- fill('
<section class="slide dark close" data-label="Decisions">
  <p class="kicker">What we are asking for</p>
  <h2>Three decisions this quarter</h2>
  <ol class="decisions">
    <li><b>Approve the split.</b> {{top}} gets the largest share; every segment keeps at least {{floor}}.</li>
    <li><b>Hold out 20%.</b> No campaign goes out without a randomized comparison group.</li>
    <li><b>Reallocate in January.</b> Money follows measured lift, not predicted return.</li>
  </ol>
  <p class="foot">Method, diagnostics and assumptions are in the <a href="report.html">full report</a>. Assumed {{margin}} gross margin; past coupon redemption used as a stand-in for responsiveness.</p>
</section>', top = esc(bt$segment[1]), floor = pct(FLOOR_PCT), margin = pct(ASSUMP$margin))

slides <- c(s_cover, s_return, s_matrix, s_portraits, s_model, s_plan, s_why, s_robust, s_sim, s_test, s_close)

# ---- Assemble -------------------------------------------------------------------
css <- readLines("R/deck.css", warn = FALSE)
js  <- readLines("R/deck.js",  warn = FALSE)
html <- c('<!DOCTYPE html><html lang="en"><head><meta charset="utf-8">',
          '<meta name="viewport" content="width=device-width, initial-scale=1">',
          '<title>Where the next $1M should go</title>',
          '<style>', css, '</style></head><body>',
          '<div class="progress" aria-hidden="true"><b id="bar"></b></div>',
          '<div class="counter" id="counter" aria-live="polite"></div>',
          '<main id="deck">', slides, '</main>',
          sprintf('<script>window.SIM = %s;</script>', toJSON(sim, auto_unbox = TRUE, digits = 8)),
          '<script>', js, '</script></body></html>')
writeLines(html, "deck.html", useBytes = TRUE)
message("Wrote deck.html (", length(slides), " slides). Open it in a browser.")
