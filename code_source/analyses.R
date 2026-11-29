langues <- c(c = "C", `c++` = "C++", java = "Java")
couleurs_langues <- c(C = "#5b4a9b", `C++` = "#6b52a9", Java = "#774d90")
couleurs_verdicts <- c(Accepted = "#397c70", `Wrong Answer` = "#8672c2",
  `Compilation Error` = "#b66a46", `Presentation Error` = "#527fa0",
  `Runtime Error` = "#a05f7b", `Time Limit Exceeded` = "#777e94", `Memory Limit Exceeded` = "#8b773e")
verdicts_fr <- c(Accepted = "Accepté", `Wrong Answer` = "Mauvaise réponse",
  `Compilation Error` = "Compilation", `Presentation Error` = "Format",
  `Runtime Error` = "Exécution", `Time Limit Exceeded` = "Temps dépassé", `Memory Limit Exceeded` = "Mémoire dépassée")

nombre_fr <- function(x) format(x, trim = TRUE, decimal.mark = ",", big.mark = "\u202f", scientific = FALSE)
pourcentage <- function(x) ifelse(is.na(x), "—", paste0(formatC(100 * x, digits = 1, format = "f", decimal.mark = ","), " %"))
points <- function(x) ifelse(is.na(x), "—", paste0(formatC(100 * x, digits = 1, format = "f", decimal.mark = ","), " pts"))

compter_groupes <- function(donnees, colonne) {
  if (!nrow(donnees)) return(data.frame(groupe = character(), total = integer(), reussites = integer(), taux = numeric()))
  mesures <- aggregate(cbind(total = rep(1L, nrow(donnees)), reussites = as.integer(donnees$reussite)),
                        list(groupe = donnees[[colonne]]), sum)
  mesures$taux <- mesures$reussites / mesures$total
  mesures
}

apparier_tentatives <- function(donnees) {
  essais <- donnees[donnees$attempt_number %in% c(1L, 2L),
                    c("user_id", "problem_id", "attempt_number", "reussite")]
  cle <- essais[c("user_id", "problem_id", "attempt_number")]
  essais <- essais[!(duplicated(cle) | duplicated(cle, fromLast = TRUE)), ]
  champs <- c("user_id", "problem_id", "reussite")
  paires <- merge(essais[essais$attempt_number == 1L, champs], essais[essais$attempt_number == 2L, champs],
                   by = c("user_id", "problem_id"), suffixes = c("_1", "_2"))
  paires$ecart <- as.integer(paires$reussite_2) - as.integer(paires$reussite_1)
  paires
}

apparier_langages <- function(donnees) {
  champs <- c("user_id", "problem_id", "programming_language", "reussite")
  d <- donnees[donnees$programming_language %in% c("c", "c++"), champs]
  if (!nrow(d)) return(data.frame(user_id = character(), ecart = numeric()))
  taux <- aggregate(reussite ~ user_id + problem_id + programming_language, d, mean)
  colonnes <- c("user_id", "problem_id", "reussite")
  paires <- merge(taux[taux$programming_language == "c", colonnes], taux[taux$programming_language == "c++", colonnes],
                   by = c("user_id", "problem_id"), suffixes = c("_c", "_cpp"))
  paires$ecart <- paires$reussite_cpp - paires$reussite_c
  paires
}

estimer <- function(valeurs, graine, tester = FALSE) {
  n <- length(valeurs)
  if (n < 2L) return(list(n = n, estimation = if (n) valeurs[1] else NA_real_, ic = c(NA_real_, NA_real_), p = NA_real_))
  withr::with_seed(graine, {
    estimation <- mean(valeurs)
    bootstrap <- colMeans(matrix(sample(valeurs, n * 20000L, replace = TRUE), nrow = n))
    p <- NA_real_
    if (tester) {
      signes <- matrix(sample(c(-1, 1), n * 50000L, replace = TRUE), nrow = n)
      simules <- colMeans(signes * valeurs)
      p <- (1 + sum(abs(simules) >= abs(estimation) - 1e-12)) / 50001
    }
    list(n = n, estimation = estimation, ic = unname(quantile(bootstrap, c(.025, .975))), p = p)
  })
}

calculer_tests <- function(donnees) {
  lang <- apparier_langages(donnees)
  essais <- apparier_tentatives(donnees)
  tests <- list(estimer(as.numeric(tapply(lang$ecart, lang$user_id, mean)), 3914L, TRUE),
                estimer(as.numeric(tapply(essais$ecart, essais$user_id, mean)), 3915L, TRUE),
                estimer(as.numeric(tapply(donnees$reussite, donnees$user_id, mean)), 3916L))
  p <- p.adjust(vapply(tests[1:2], `[[`, numeric(1), "p"), method = "holm")
  tests[[1]]$p <- p[1]
  tests[[2]]$p <- p[2]
  tests[[1]]$paires <- nrow(lang)
  tests[[2]]$paires <- nrow(essais)
  tests
}

theme_code <- function() {
  theme_minimal(base_size = 12, base_family = "sans") +
    theme(plot.background = element_blank(),
          text = element_text(color = "#273149"), axis.text = element_text(color = "#58647a"),
          axis.title = element_blank(), panel.grid.minor = element_blank(),
          panel.grid.major.x = element_line(color = "#edf0f5"),
          panel.grid.major.y = element_blank(), plot.margin = margin(10, 18, 8, 10),
          legend.position = "none")
}

graphique_langages <- function(donnees) {
  t <- compter_groupes(donnees, "programming_language")
  t$langue <- factor(unname(langues[t$groupe]), levels = rev(unname(langues)))
  dans_barre <- t$taux > .68
  t$retrait <- ifelse(dans_barre, 1.08, -.12)
  t$couleur_texte <- ifelse(dans_barre, "#ffffff", "#202940")
  ggplot(t, aes(taux, langue, fill = langue)) +
    geom_col(width = .46) +
    geom_text(aes(label = pourcentage(taux),
                  hjust = retrait, color = couleur_texte), size = 3.5, fontface = "bold") +
    scale_fill_manual(values = couleurs_langues) +
    scale_color_identity() +
    scale_x_continuous(labels = function(x) paste0(x*100, " %"), breaks = seq(0, 1, .25),
                       limits = c(0, 1.32), expand = expansion(mult = 0)) + theme_code()
}

graphique_verdicts <- function(donnees) {
  effectifs <- table(donnees$final_verdict)
  if (!length(effectifs)) return(ggplot() + theme_void())
  effectifs <- data.frame(verdict = as.character(names(effectifs)), total = as.integer(effectifs))
  ggplot(effectifs, aes(x = 2, y = total, fill = verdict)) +
    geom_col(width = .75, color = "white", linewidth = .9) +
    scale_fill_manual(values = couleurs_verdicts) + xlim(.85, 2.4) +
    coord_polar(theta = "y", clip = "off") + theme_void() + theme(legend.position = "none")
}

graphique_tentatives <- function(paires) {
  d <- data.frame(essai = factor(c("Premier essai", "Deuxième essai"), levels = c("Premier essai", "Deuxième essai")),
                  taux = c(mean(paires$reussite_1), mean(paires$reussite_2)))
  ggplot(d, aes(essai, taux, fill = essai)) + geom_col(width = .38) +
    geom_text(aes(label = pourcentage(taux)), vjust = -.65, size = 4, fontface = "bold", color = "#29344a") +
    scale_fill_manual(values = c("#a99bcc", "#397c70")) +
    scale_y_continuous(labels = function(x) paste0(x*100, " %"), breaks = seq(0, 1, .25),
                       limits = c(0, 1.13), expand = expansion(mult = 0)) + theme_code() +
    theme(panel.grid.major.x = element_blank(), panel.grid.major.y = element_line(color = "#edf0f5"))
}

graphique_code <- function(donnees) {
  d <- donnees
  d$langue <- factor(unname(langues[d$programming_language]), levels = unname(langues))
  d$resultat <- factor(ifelse(d$reussite, "Accepté", "Non accepté"), levels = c("Accepté", "Non accepté"))
  ggplot(d, aes(langue, code_line_count, fill = resultat)) +
    geom_boxplot(width = .62, outlier.alpha = .2, outlier.size = 1) +
    scale_fill_manual(values = c("#65a293", "#ae9bd0")) + labs(y = "Lignes non vides") + theme_code() +
    theme(legend.position = "bottom", legend.title = element_blank(), axis.title.y = element_text(),
          panel.grid.major.x = element_blank(), panel.grid.major.y = element_line(color = "#edf0f5"))
}
