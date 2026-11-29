# Dans RStudio : source("preparation.R", encoding = "UTF-8")
# Puis : donnees <- preparer_donnees()

chemin_base_publique <- file.path("data", "codestream.sqlite")

compter_lignes_code <- function(codes) {
  vapply(strsplit(codes, "\r\n|\n|\r"),
         function(lignes) sum(nzchar(trimws(lignes))), integer(1))
}

lire_soumissions <- function(mot_de_passe) {
  if (file.exists(chemin_base_publique)) {
    connexion <- DBI::dbConnect(RSQLite::SQLite(), dbname = chemin_base_publique, flags = RSQLite::SQLITE_RO)
    on.exit(DBI::dbDisconnect(connexion), add = TRUE)
    return(DBI::dbGetQuery(connexion, "
      SELECT submission_id, user_id, problem_id, attempt_number,
             programming_language, code_line_count, final_verdict
      FROM submission
      ORDER BY submission_id
    "))
  }

  if (is.null(mot_de_passe)) {
    mot_de_passe <- Sys.getenv("CODESTREAM_DB_PASSWORD", unset = NA_character_)
  }
  if (is.na(mot_de_passe)) {
    if (!requireNamespace("rstudioapi", quietly = TRUE) || !rstudioapi::isAvailable()) {
      stop("Ouvre le script dans RStudio ou configure CODESTREAM_DB_PASSWORD.", call. = FALSE)
    }
    mot_de_passe <- rstudioapi::askForPassword("Entre ton mot de passe MySQL")
    if (is.null(mot_de_passe)) stop("Connexion annul\u00e9e.", call. = FALSE)
  }

  connexion <- DBI::dbConnect(
    RMariaDB::MariaDB(),
    dbname = Sys.getenv("CODESTREAM_DB_NAME", unset = "codestream"),
    host = Sys.getenv("CODESTREAM_DB_HOST", unset = "127.0.0.1"),
    port = as.integer(Sys.getenv("CODESTREAM_DB_PORT", unset = "3306")),
    username = Sys.getenv("CODESTREAM_DB_USER", unset = "root"),
    password = mot_de_passe,
    mysql = TRUE
  )
  on.exit(DBI::dbDisconnect(connexion), add = TRUE)

  soumissions <- DBI::dbGetQuery(connexion, "
    SELECT submission_id, user_id, problem_id, attempt_number,
           programming_language, source_code, final_verdict
    FROM submission
    ORDER BY submission_id
  ")
  soumissions$code_line_count <- compter_lignes_code(soumissions$source_code)
  soumissions
}

preparer_donnees <- function(chemin_exercices = NULL, mot_de_passe = NULL) {
  pilote <- if (file.exists(chemin_base_publique)) "RSQLite" else "RMariaDB"
  packages <- c("DBI", pilote, "jsonlite")
  disponibles <- vapply(packages, requireNamespace, logical(1), quietly = TRUE)
  if (!all(disponibles)) {
    stop("Packages R requis : ", paste(packages[!disponibles], collapse = ", "),
         call. = FALSE)
  }

  if (is.null(chemin_exercices)) {
    chemins <- c(
      file.path("data", "problem_data.csv"),
      file.path("..", "data", "problem_data.csv"),
      file.path(Sys.getenv("USERPROFILE", unset = path.expand("~")),
                "Downloads", "problem_data.csv")
    )
    chemin_exercices <- chemins[file.exists(chemins)][1L]
  }
  if (is.na(chemin_exercices) || !file.exists(chemin_exercices)) {
    stop("Fichier problem_data.csv introuvable. Indique son chemin \u00e0 preparer_donnees().",
         call. = FALSE)
  }

  exercices <- utils::read.csv(
    chemin_exercices,
    encoding = "UTF-8",
    check.names = FALSE,
    colClasses = "character",
    na.strings = character(),
    fill = FALSE
  )
  names(exercices) <- sub("^\ufeff", "", names(exercices))
  champs_exercices <- c("problem_id", "problem_description", "evaluation_test_cases")
  if (!all(champs_exercices %in% names(exercices))) {
    stop("Le CSV doit contenir problem_id, problem_description et evaluation_test_cases.",
         call. = FALSE)
  }
  if (anyNA(exercices$problem_id) || any(!nzchar(trimws(exercices$problem_id))) ||
      anyDuplicated(exercices$problem_id) > 0L) {
    stop("Chaque exercice doit avoir un problem_id renseign\u00e9 et unique.", call. = FALSE)
  }
  exercices$test_case_count <- vapply(exercices$evaluation_test_cases, function(texte) {
    length(jsonlite::fromJSON(texte, simplifyVector = FALSE))
  }, integer(1))

  soumissions <- lire_soumissions(mot_de_passe)
  if (nrow(soumissions) == 0L || anyNA(soumissions$submission_id) ||
      anyDuplicated(soumissions$submission_id) > 0L) {
    stop("V\u00e9rifie que la table submission contient les soumissions et leurs identifiants uniques.",
         call. = FALSE)
  }
  ids_sans_exercice <- setdiff(soumissions$problem_id, exercices$problem_id)
  if (length(ids_sans_exercice) > 0L) {
    stop("Exercices absents du CSV : ", paste(ids_sans_exercice, collapse = ", "),
         call. = FALSE)
  }

  soumissions$reussite <- soumissions$final_verdict == "Accepted"

# Jointure (Submissions + Exercices)
  donnees <- merge(soumissions, exercices, by = "problem_id", all.x = TRUE, sort = FALSE)
  if (nrow(donnees) != nrow(soumissions)) {
    stop("La jointure a modifi\u00e9 le nombre de soumissions.", call. = FALSE)
  }
  donnees[match(soumissions$submission_id, donnees$submission_id), , drop = FALSE]
}
