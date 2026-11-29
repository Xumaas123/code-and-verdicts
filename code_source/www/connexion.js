function installerFormulaireMysql() {
  function afficherAttente(attente) {
    const bouton = document.getElementById('charger');
    const statut = document.getElementById('mysql-login-progress');
    if (!bouton || !statut) return;
    bouton.disabled = attente;
    bouton.setAttribute('aria-busy', String(attente));
    statut.textContent = attente ? 'Connexion à MySQL…' : '';
  }

  document.addEventListener('submit', event => {
    if (event.target.id !== 'mysql-login-form') return;
    event.preventDefault();
    const champ = document.getElementById('mysql_password');
    const bouton = document.getElementById('charger');
    if (!window.Shiny?.setInputValue) {
      document.getElementById('mysql-login-progress').textContent = 'Connexion à l’application indisponible. Actualise la page.';
      return;
    }
    if (bouton.disabled) return;
    afficherAttente(true);
    Shiny.setInputValue('mysql_login', champ.value, { priority: 'event' });
  });

  document.addEventListener('click', event => {
    const bouton = event.target.closest('#basculer_mdp');
    if (!bouton) return;
    const champ = document.getElementById('mysql_password');
    const visible = champ.type === 'password';
    champ.type = visible ? 'text' : 'password';
    bouton.textContent = visible ? 'Masquer' : 'Afficher';
    bouton.setAttribute('aria-pressed', String(visible));
    champ.focus();
  });

  Shiny.addCustomMessageHandler('mysql-login-ready', message => {
    Shiny.setInputValue('mysql_login', null);
    afficherAttente(message.attente);
  });
  Shiny.addCustomMessageHandler('mysql-deconnecte', message => document.getElementById(message.id)?.focus());
  window.jQuery(document).on('shown.bs.modal', () => document.getElementById('mysql_password')?.focus());
}

function initialiserInterface() {
  installerFormulaireMysql();
  const sections = [...document.querySelectorAll('.main-nav [data-section]')];
  window.jQuery(document).on('shiny:inputchanged', event => {
    if (event.name !== 'page') return;
    for (const section of sections) {
      if (section.dataset.section === event.value) {
        section.setAttribute('aria-current', 'page');
      } else {
        section.removeAttribute('aria-current');
      }
    }
  });
}

if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', initialiserInterface, { once: true });
} else {
  initialiserInterface();
}
