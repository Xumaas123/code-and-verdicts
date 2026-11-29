library(shiny)
library(ggplot2)
source("preparation.R", local = TRUE, encoding = "UTF-8")
source("analyses.R", local = TRUE, encoding = "UTF-8")
edition_publique <- file.exists(chemin_base_publique)

panneau <- function(titre, ..., sous_titre = NULL, classe = NULL) {
  tags$section(class = paste("panel", classe),
    tags$div(class = "panel-heading", tags$h2(titre), if (!is.null(sous_titre)) tags$p(sous_titre)), ...)
}

bouton_export_graphique <- function(id, libelle = "Exporter le graphique") {
  conditionalPanel("output.graphiques_visibles === 'oui'",
    downloadButton(id, libelle, class = "button-light export"))
}

liens <- list(
  overview = c("Vue d’ensemble", "table-cells-large"), languages = c("Langages et verdicts", "chart-column"),
  exercises = c("Exercices", "list-check"), attempts = c("Tentatives", "rotate-right"), statistics = c("Tests statistiques", "chart-line")
)
plage_initiale <- c(1L, 36L)
message_aucun_resultat <- "Aucune soumission pour ces filtres."

ui <- fluidPage(
  title = "Code & Verdicts · Analyse des soumissions", lang = "fr",
  theme = bslib::bs_theme(version = 5, primary = "#5e4ba4"),
  tags$head(tags$meta(name = "description", content = "Explorer la réussite aux exercices de programmation avec Code & Verdicts."),
            tags$link(rel = "stylesheet", href = "styles.css"),
            tags$script(src = "connexion.js", defer = "defer"),
            tags$script(src = "vagues.js", defer = "defer")),
  tags$canvas(id = "fond_vagues", `aria-hidden` = "true"),
  tags$div(class = "workspace",
    tags$header(class = "app-header",
      tags$div(class = "brand", tags$span(class = "brand-icon", icon("code")), tags$strong("Code & Verdicts")),
      tags$nav(class = "main-nav", `aria-label` = "Sections de l’application",
        lapply(names(liens), function(id) {
          actionLink(paste0("nav_", id), liens[[id]][1], icon(liens[[id]][2]),
                     class = "nav-action", `data-section` = id,
                     `aria-current` = if (id == "overview") "page" else NULL)
        })),
      conditionalPanel("output.mysql_connecte === 'oui'",
        downloadButton("export_csv", "Exporter CSV", class = "button-primary header-export"))
    ),
    tags$section(class = "filter-bar", `aria-label` = "Filtres des soumissions",
      tags$div(class = "connection-slot", role = "status", uiOutput("etat_connexion")),
      tags$div(class = "filter-language",
        selectInput("langage", "Langage", c("Tous les langages" = "", "C" = "c", "C++" = "c++", "Java" = "java"))),
      tags$div(class = "filter-exercise",
        selectizeInput("exercice", "Exercice", c("Tous les exercices" = ""), multiple = FALSE)),
      tags$div(class = "filter-range",
        sliderInput("rang", "Numéro de tentative", min = plage_initiale[1], max = plage_initiale[2],
                    value = plage_initiale, step = 1L, sep = "")),
      actionButton("reinitialiser", "Réinitialiser", icon("arrow-rotate-left"), class = "button-reset"),
      if (!edition_publique) tags$div(class = "filter-connection",
        actionButton("connexion", "Connexion", icon("database"), class = "button-light", `aria-label` = "Connexion MySQL"),
        conditionalPanel("output.mysql_connecte === 'oui'",
          actionButton("deconnexion", "Déconnexion", icon("right-from-bracket"), class = "button-light",
                       `aria-label` = "Déconnexion")))
    ),
    tags$main(class = "main-area", id = "contenu",
      tags$div(class = "main-content",
        tabsetPanel(id = "page", type = "hidden", selected = "overview",
          tabPanel("Vue d’ensemble", value = "overview",
            tags$div(class = "page-heading", tags$h1("Réussite aux exercices"),
              tags$p("Explorez les résultats par langage, exercice et numéro de tentative.")),
            uiOutput("indicateurs"),
            conditionalPanel("output.graphiques_visibles === 'oui'",
              tags$div(class = "dashboard-grid",
                panneau("Répartition des verdicts",
                        tags$div(class = "donut", plotOutput("diagramme_verdicts", height = "210px"),
                          tags$div(class = "donut-center",
                            textOutput("total_verdicts", container = tags$strong), tags$span("soumissions"))),
                        uiOutput("legende_verdicts"), classe = "verdict-panel"),
                panneau("Réussite par langage", plotOutput("apercu_langages", height = "231px"),
                        sous_titre = "Part des soumissions acceptées", classe = "language-panel"),
                panneau("Exercices les plus tentés", uiOutput("exercices_frequents")),
                panneau("Premier et deuxième essai", plotOutput("apercu_tentatives", height = "211px"),
                        sous_titre = "Essais appariés · filtres Langage et Exercice", classe = "attempt-panel")
              ))),
          tabPanel("Langages et verdicts", value = "languages",
            tags$div(class = "page-heading", tags$h1("Langages et verdicts"), tags$p("Comparez les taux de réussite et les types d’échec.")),
            tags$div(class = "equal-grid",
              panneau("Réussite par langage", plotOutput("details_langages", height = "250px"),
                      bouton_export_graphique("export_png")),
              panneau("Verdicts par langage", tags$div(class = "table-scroll", tableOutput("table_verdicts")),
                      bouton_export_graphique("export_png_verdicts", "Exporter le diagramme des verdicts"))),
            panneau("Longueur du code par verdict", plotOutput("longueur_code", height = "325px"),
                    bouton_export_graphique("export_png_code"),
                    sous_titre = "Nombre de lignes non vides par soumission")),
          tabPanel("Exercices", value = "exercises",
            tags$div(class = "page-heading", tags$h1("Exercices"), tags$p("Comparez les résultats et consultez les énoncés.")),
            tags$div(class = "exercise-grid",
              panneau("Résultats par exercice", selectInput("tri_exercices", "Trier par", c("Nombre de soumissions" = "total", "Taux de réussite" = "taux", "Nombre de cas de test" = "tests")),
                tags$div(class = "table-scroll tall-table", tableOutput("table_exercices"))),
              panneau("Énoncé", selectInput("detail_exercice", "Choisir un exercice", choices = character()),
                      uiOutput("enonce")))),
          tabPanel("Tentatives", value = "attempts",
            tags$div(class = "page-heading", tags$h1("Tentatives"),
              tags$p("On compare les essais 1 et 2 lorsqu’ils sont tous les deux présents et uniques pour la même personne et le même exercice.")),
            tags$div(class = "equal-grid",
              panneau("Réussite au premier et au deuxième essai", plotOutput("comparaison_tentatives", height = "280px"),
                      bouton_export_graphique("export_png_essais")),
              panneau("Transitions entre les deux essais", tableOutput("transitions"),
                       tags$p(class = "context-note", "Ce graphique et ce tableau utilisent les filtres Langage et Exercice. La plage de rangs s’applique aux autres analyses descriptives."))),
            panneau("Résultats par rang", tags$div(class = "table-scroll tall-table", tableOutput("table_rangs")))),
          tabPanel("Tests statistiques", value = "statistics",
            tags$div(class = "page-heading", tags$h1("Tests statistiques"),
              tags$p("L’analyse porte sur les exercices sélectionnés. Dans chaque carte, les utilisateurs pris en compte ont tous le même poids. Les écarts sont exprimés en points de pourcentage.")),
            uiOutput("resultats_tests"),
            tags$details(class = "panel methode", tags$summary("Méthode et conditions d’interprétation"),
              tags$p("Pour tester un écart dans les deux sens, on compare l’écart moyen observé à 50 000 simulations où le signe de l’écart de chaque utilisateur est inversé au hasard. Le test suppose des utilisateurs indépendants et des écarts symétriques sous l’hypothèse d’un écart moyen nul. Les exercices observés sont considérés comme fixes."),
              tags$p("La correction de Holm tient compte des deux tests au seuil de 5 %. Les intervalles à 95 % expriment l’incertitude des estimations et sont calculés à partir de 20 000 rééchantillonnages d’utilisateurs."),
              tags$p("Les résultats décrivent les soumissions observées. L’expérience des utilisateurs, les exercices choisis et la décision de retenter peuvent aussi contribuer aux écarts."),
              if (edition_publique) tags$p(
                tags$a("CodeStream v2", href = "https://doi.org/10.17632/n77t7z9zcr.2"),
                " — Nazira Jesmin Lina, Syed Mumtahin Mahmud, Mahmudul Hasan, Md Fahim Arefin, Redwan Ahmed Rizvee, Md Mahmudur Rahman et Md Mosaddek Khan. Licence ",
                tags$a("CC BY 4.0", href = "https://creativecommons.org/licenses/by/4.0/"),
                ". Cette version conserve les mesures extraites des soumissions et remplace le code source par son nombre de lignes non vides."))
          ))
      )
    ),
    tags$footer(class = "app-footer",
      tags$button(id = "basculer_vagues", type = "button", class = "btn button-light", hidden = NA,
        "Mettre les vagues en pause"))
  )
)

server <- function(input, output, session) {
  donnees <- reactiveVal(NULL)
  erreur <- reactiveVal(NULL)

  charger <- function(mot_de_passe = NULL) {
    erreur(NULL)
    tryCatch({
      d <- preparer_donnees(mot_de_passe = mot_de_passe)
      donnees(d)
      ids <- sort(unique(d$problem_id))
      updateSelectizeInput(session, "exercice", choices = c("Tous les exercices" = "", ids), selected = "")
      updateSelectInput(session, "detail_exercice", choices = ids, selected = ids[1])
      updateSliderInput(session, "rang", min = min(d$attempt_number), max = max(d$attempt_number), value = range(d$attempt_number))
      if (!edition_publique) removeModal()
    }, error = function(e) {
      if (edition_publique) {
        message("Chargement de la base publique impossible. ", conditionMessage(e))
        erreur("Les données sont temporairement indisponibles.")
        return(invisible(NULL))
      }
      message_mysql <- conditionMessage(e)
      if (grepl("access denied", message_mysql, ignore.case = TRUE)) {
        compte <- Sys.getenv("CODESTREAM_DB_USER", unset = "root")
        message_mysql <- paste0("MySQL a refusé le mot de passe pour « ", compte, " ». Utilise le même mot de passe que dans Workbench.")
      }
      erreur(message_mysql)
    })
  }

  ouvrir_connexion <- function(effacer_erreur = TRUE) {
    req(!edition_publique)
    if (effacer_erreur) erreur(NULL)
    showModal(modalDialog(title = "Connexion à Code & Verdicts",
      tags$p("Connectez-vous au serveur MySQL local pour charger les soumissions."),
      tags$form(id = "mysql-login-form",
        tags$label(`for` = "mysql_password", class = "form-label", "Mot de passe MySQL"),
        tags$div(class = "password-row",
          tags$input(id = "mysql_password", type = "password", class = "form-control",
            autocomplete = "current-password", placeholder = "Mot de passe utilisé dans Workbench",
            `aria-describedby` = "erreur_connexion"),
          tags$button(id = "basculer_mdp", type = "button", class = "btn button-light",
            `aria-controls` = "mysql_password", `aria-pressed` = "false", "Afficher")),
        tags$div(id = "mysql-login-progress", role = "status", `aria-live` = "polite"),
        textOutput("erreur_connexion")),
      footer = tagList(modalButton("Annuler"), tags$button(id = "charger", type = "submit",
        form = "mysql-login-form", class = "btn button-primary", "Charger les données"))))
  }

  session$onFlushed(function() {
    if (edition_publique) return(charger())
    mot_de_passe <- Sys.getenv("CODESTREAM_DB_PASSWORD", unset = NA_character_)
    if (is.na(mot_de_passe)) {
      ouvrir_connexion()
    } else {
      charger(mot_de_passe)
      if (is.null(isolate(donnees()))) ouvrir_connexion(effacer_erreur = FALSE)
    }
  }, once = TRUE)
  observeEvent(input$connexion, ouvrir_connexion())
  observeEvent(input$deconnexion, {
    req(!edition_publique)
    donnees(NULL)
    erreur(NULL)
    updateSelectInput(session, "langage", selected = "")
    updateSelectizeInput(session, "exercice", choices = c("Tous les exercices" = ""), selected = "")
    updateSelectInput(session, "detail_exercice", choices = character(), selected = character())
    updateSliderInput(session, "rang", min = plage_initiale[1], max = plage_initiale[2], value = plage_initiale)
    session$sendCustomMessage("mysql-deconnecte", list(id = "connexion"))
  })
  observeEvent(input$mysql_login, {
    req(!edition_publique)
    on.exit(session$sendCustomMessage("mysql-login-ready", list(attente = FALSE)), add = TRUE)
    if (!nzchar(input$mysql_login)) {
      erreur("Saisis ton mot de passe MySQL.")
    } else {
      charger(input$mysql_login)
    }
  })
  output$erreur_connexion <- renderText(erreur())
  output$etat_connexion <- renderUI({
    chargees <- !is.null(donnees())
    libelle <- if (edition_publique) {
      if (chargees) "Données chargées" else if (is.null(erreur())) "Chargement des données…" else "Données indisponibles"
    } else {
      if (chargees) "MySQL connecté" else "MySQL déconnecté"
    }
    tags$span(class = if (chargees) "status online" else "status offline", libelle)
  })
  output$mysql_connecte <- renderText(if (is.null(donnees())) "non" else "oui")
  outputOptions(output, "mysql_connecte", suspendWhenHidden = FALSE)

  observeEvent(input$reinitialiser, {
    updateSelectInput(session, "langage", selected = "")
    updateSelectizeInput(session, "exercice", selected = "")
    if (!is.null(donnees())) updateSliderInput(session, "rang", value = range(donnees()$attempt_number))
  })
  for (id in names(liens)) local({
    page_id <- id
    observeEvent(input[[paste0("nav_", page_id)]], updateTabsetPanel(session, "page", selected = page_id))
  })

  par_exercice <- reactive({
    d <- donnees()
    attente <- if (edition_publique) {
      if (is.null(erreur())) "Chargement des données…" else erreur()
    } else "Connectez-vous à MySQL pour charger les données."
    validate(need(!is.null(d), attente))
    if (!is.null(input$exercice) && nzchar(input$exercice)) d <- d[d$problem_id == input$exercice, , drop = FALSE]
    d
  })
  par_langage <- reactive({
    d <- par_exercice()
    if (!is.null(input$langage) && nzchar(input$langage)) d <- d[d$programming_language == input$langage, , drop = FALSE]
    d
  })
  filtre <- reactive({
    d <- par_langage()
    req(length(input$rang) == 2L)
    d[d$attempt_number >= input$rang[1] & d$attempt_number <= input$rang[2], , drop = FALSE]
  })
  soumissions_non_vides <- reactive({
    d <- filtre()
    validate(need(nrow(d) > 0L, message_aucun_resultat))
    d
  })
  output$graphiques_visibles <- renderText({
    if (!is.null(donnees()) && nrow(filtre()) > 0L) "oui" else "non"
  })
  outputOptions(output, "graphiques_visibles", suspendWhenHidden = FALSE)

  paires <- reactive(apparier_tentatives(par_langage()))
  tests <- reactive(calculer_tests(par_exercice()))
  exercice_resume <- reactive({
    d <- soumissions_non_vides()
    t <- compter_groupes(d, "problem_id")
    t$tests <- d$test_case_count[match(t$groupe, d$problem_id)]
    t
  })

  output$indicateurs <- renderUI({
    d <- filtre()
    elements <- list(c("Soumissions", nombre_fr(nrow(d)), "code"), c("Utilisateurs", nombre_fr(length(unique(d$user_id))), "users"),
      c("Exercices", nombre_fr(length(unique(d$problem_id))), "list-check"), c("Réussites", nombre_fr(sum(d$reussite)), "check"),
      c("Taux de réussite", pourcentage(if (nrow(d)) mean(d$reussite) else 0), "chart-line"))
    tagList(
      tags$div(class = "metrics", lapply(seq_along(elements), function(i) {
        e <- elements[[i]]
        tags$div(class = paste0("metric metric-", i), tags$div(class = "metric-icon", icon(e[3])),
                 tags$div(tags$small(e[1]), tags$strong(e[2])))
      })),
      if (!nrow(d)) tags$p(class = "empty-results", role = "status", message_aucun_resultat)
    )
  })

  output$total_verdicts <- renderText(nombre_fr(nrow(soumissions_non_vides())))
  output$diagramme_verdicts <- renderPlot(graphique_verdicts(soumissions_non_vides()), res = 100, bg = "transparent")
  output$legende_verdicts <- renderUI({
    d <- filtre()
    if (!nrow(d)) return(NULL)
    effectifs <- table(factor(d$final_verdict, levels = names(verdicts_fr)))
    tags$ul(class = "donut-legend", lapply(names(effectifs)[effectifs > 0], function(v) {
      tags$li(tags$span(class = "legend-dot", style = paste0("background:", couleurs_verdicts[v])),
              tags$span(verdicts_fr[v]), tags$strong(pourcentage(effectifs[v] / nrow(d))))
    }))
  })

  for (id in c("apercu_langages", "details_langages")) local({
    nom <- id
    output[[nom]] <- renderPlot(graphique_langages(soumissions_non_vides()), res = 103, bg = "transparent")
  })
  for (id in c("apercu_tentatives", "comparaison_tentatives")) local({
    nom <- id
    output[[nom]] <- renderPlot({
      soumissions_non_vides()
      p <- paires()
      validate(need(nrow(p) > 0L, "Aucune paire d’essais 1 et 2 pour ces filtres."))
      graphique_tentatives(p)
    }, res = 103, bg = "transparent")
  })
  output$longueur_code <- renderPlot(graphique_code(soumissions_non_vides()), res = 103, bg = "transparent")

  output$exercices_frequents <- renderUI({
    t <- exercice_resume()
    t <- head(t[order(-t$total, t$groupe), ], 4L)
    tags$ul(class = "exercise-list", lapply(seq_len(nrow(t)), function(i) {
      tags$li(tags$span(class = "exercise-code", icon("code")), tags$div(tags$strong(t$groupe[i]),
        tags$small(paste(nombre_fr(t$total[i]), "tentatives"))), tags$span(class = "rate", pourcentage(t$taux[i])))
    }))
  })

  output$table_verdicts <- renderTable({
    d <- soumissions_non_vides()
    t <- table(Langage = langues[d$programming_language], Verdict = verdicts_fr[d$final_verdict])
    as.data.frame.matrix(t) |>
      transform(Langage = rownames(t)) |>
      (function(x) x[c("Langage", setdiff(names(x), "Langage"))])()
  }, rownames = FALSE, striped = TRUE, spacing = "s", digits = 0)

  output$table_exercices <- renderTable({
    t <- exercice_resume()
    t <- t[order(-t[[req(input$tri_exercices)]], t$groupe), ]
    data.frame(Exercice = t$groupe, Soumissions = t$total, Réussites = t$reussites,
               `Taux de réussite` = pourcentage(t$taux), `Cas de test` = t$tests, check.names = FALSE)
  }, striped = TRUE, spacing = "s", digits = 0)

  output$enonce <- renderUI({
    d <- req(donnees())
    r <- d[match(req(input$detail_exercice), d$problem_id), ]
    req(!is.na(r$problem_id))
    tags$div(tags$p(class = "context-note", paste(r$test_case_count, "cas de test fournis")),
             tags$pre(class = "statement", r$problem_description))
  })

  output$transitions <- renderTable({
    soumissions_non_vides()
    p <- paires()
    validate(need(nrow(p), "Aucune paire d’essais 1 et 2 pour ces filtres."))
    etat <- function(x) factor(ifelse(x, "Réussite", "Échec"), levels = c("Échec", "Réussite"))
    t <- as.data.frame(table(etat(p$reussite_1), etat(p$reussite_2)))
    names(t) <- c("Premier essai", "Deuxième essai", "Paires")
    t
  }, striped = TRUE, spacing = "s", digits = 0)

  output$table_rangs <- renderTable({
    t <- compter_groupes(soumissions_non_vides(), "attempt_number")
    data.frame(Rang = t$groupe, Soumissions = t$total, Réussites = t$reussites, `Taux de réussite` = pourcentage(t$taux), check.names = FALSE)
  }, striped = TRUE, spacing = "s", digits = 0)

  output$resultats_tests <- renderUI({
    soumissions_non_vides()
    resultats <- tests()
    titres <- c("C++ comparé au C", "Deuxième essai comparé au premier", "Taux moyen par utilisateur")
    descriptions <- c(
      "Taux en C++ moins taux en C, pour les mêmes utilisateurs et exercices.",
      "Taux au deuxième essai moins taux au premier. Chaque rang doit apparaître une seule fois pour la même personne et le même exercice.",
      "Moyenne des taux de réussite individuels.")
    conclusions <- list(
      c("Sur les exercices comparés, le taux moyen par utilisateur est plus élevé en C++ qu’en C.",
        "Sur les exercices comparés, le taux moyen par utilisateur est plus élevé en C qu’en C++."),
      c("Dans les paires observées, le taux moyen par utilisateur est plus élevé au deuxième essai.",
        "Dans les paires observées, le taux moyen par utilisateur est plus élevé au premier essai."))
    tags$div(class = "test-grid", lapply(seq_along(titres), function(i) {
      t <- resultats[[i]]
      format_mesure <- if (i == 3L) pourcentage else points
      estimation <- format_mesure(t$estimation)
      if (i < 3L && isTRUE(t$estimation > 0)) estimation <- paste0("+", estimation)
      p_value <- if (is.na(t$p)) NULL else if (t$p < .001) "p ajustée < 0,001" else paste("p ajustée =", formatC(t$p, digits = 3, format = "f", decimal.mark = ","))
      effectif <- paste(nombre_fr(t$n), if (t$n < 2L) "utilisateur" else "utilisateurs")
      paires_affichees <- if (!is.null(t$paires)) paste(nombre_fr(t$paires), if (t$paires < 2L) "paire" else "paires")
      interpretation <- if (t$n == 0L) {
        "Aucun utilisateur comparable pour les exercices sélectionnés."
      } else if (i == 3L && t$n == 1L) {
        "Un seul utilisateur figure dans la sélection. Sa proportion de soumissions acceptées donne le taux affiché."
      } else if (i == 3L) {
        "Ce taux donne la probabilité de tomber sur une réussite en choisissant d’abord un utilisateur au hasard, puis une de ses soumissions au hasard."
      } else if (t$n == 1L) {
        "Un seul utilisateur comparable. L’effectif est insuffisant pour le test."
      } else if (isTRUE(t$p < .05)) {
        conclusions[[i]][if (t$estimation > 0) 1L else 2L]
      } else {
        "Au seuil de 5 %, le test reste non concluant sur l’écart moyen."
      }
      panneau(titres[i], tags$strong(class = "test-value", estimation),
        if (t$n >= 2L) tags$p(class = "confidence", paste("IC à 95 % de", paste(format_mesure(t$ic), collapse = " à "))),
        tags$p(class = "sample", paste(c(effectif, paires_affichees, p_value), collapse = " · ")),
        tags$p(interpretation), sous_titre = descriptions[i], classe = "test-card")
    }))
  })

  output$export_csv <- downloadHandler(filename = function() "code-and-verdicts-soumissions.csv", content = function(fichier) {
    champs <- c("submission_id", "user_id", "problem_id", "programming_language", "attempt_number",
                "final_verdict", "code_line_count", "test_case_count")
    write.csv(filtre()[champs], fichier, row.names = FALSE, fileEncoding = "UTF-8")
  })
  exporter_graphique <- function(nom, graphique, donnees_export) {
    downloadHandler(filename = function() nom, content = function(fichier) {
      soumissions_non_vides()
      d <- donnees_export()
      validate(need(nrow(d) > 0L, message_aucun_resultat))
      ggsave(fichier, graphique(d), device = "png", width = 8, height = 4, dpi = 160, bg = "white")
    })
  }
  output$export_png <- exporter_graphique("reussite-par-langage.png", graphique_langages, filtre)
  output$export_png_verdicts <- exporter_graphique("verdicts.png", graphique_verdicts, filtre)
  output$export_png_code <- exporter_graphique("longueur-du-code.png", graphique_code, filtre)
  output$export_png_essais <- exporter_graphique("comparaison-des-essais.png", graphique_tentatives, paires)
}

shinyApp(ui, server)
