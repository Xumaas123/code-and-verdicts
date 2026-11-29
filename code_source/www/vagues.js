(() => {
  const canvas = document.getElementById('fond_vagues');
  const bouton = document.getElementById('basculer_vagues');
  const contexte = canvas?.getContext('2d');
  if (!contexte || !bouton) return;

  const mouvementReduit = matchMedia('(prefers-reduced-motion: reduce)');
  const dureeCycle = 5000;
  const bandes = [
    { niveau: 0.16, phase: 0.9, amplitude: 0.08, fond: '#b6b8e128', trait: '#f5f7ff88' },
    { niveau: 0.36, phase: 2.1, amplitude: 0.09, fond: '#b0c5ea29', trait: '#f4f8ff80' },
    { niveau: 0.54, phase: 3.4, amplitude: 0.08, fond: '#a7c0e12e', trait: '#f3faff85' },
    { niveau: 0.73, phase: 4.6, amplitude: 0.08, fond: '#a6bce52e', trait: '#f4f8ff95' },
    { niveau: 0.89, phase: 5.6, amplitude: 0.07, fond: '#8fbdd42e', trait: '#f5fbff9e' }
  ];
  let largeur = 0;
  let hauteur = 0;
  let temps = 0;
  let derniereImage = 0;
  let image = 0;
  let anime = false;

  function dessiner() {
    contexte.clearRect(0, 0, largeur, hauteur);
    const cycle = 2 * Math.PI * (temps % dureeCycle) / dureeCycle;
    const deplacement = 1.1 * Math.sin(cycle);
    const amplitudeHoule = Math.min(26, hauteur * 0.035);
    for (const bande of bandes) {
      const amplitude = Math.min(66, hauteur * bande.amplitude);
      const niveau = bande.niveau * hauteur + Math.min(16, hauteur * 0.018) * Math.sin(cycle + bande.phase);
      contexte.beginPath();
      for (let point = 0; point <= 80; point++) {
        const x = point / 80;
        const vague = amplitude * Math.sin(x * 6.8 + bande.phase - deplacement);
        const houle = amplitudeHoule * Math.sin(x * 10 + bande.phase + deplacement * 0.6);
        const y = niveau + vague + houle - x * 40;
        if (point === 0) contexte.moveTo(0, y);
        else contexte.lineTo(x * largeur, y);
      }
      contexte.strokeStyle = bande.trait;
      contexte.lineWidth = 1;
      contexte.stroke();
      contexte.lineTo(largeur, hauteur);
      contexte.lineTo(0, hauteur);
      contexte.closePath();
      contexte.fillStyle = bande.fond;
      contexte.fill();
    }
  }

  function redimensionner() {
    ({ width: largeur, height: hauteur } = canvas.getBoundingClientRect());
    if (!largeur || !hauteur) return;
    const densite = Math.min(window.devicePixelRatio || 1, 2, 4096 / Math.max(largeur, hauteur));
    canvas.width = Math.round(largeur * densite);
    canvas.height = Math.round(hauteur * densite);
    contexte.setTransform(densite, 0, 0, densite, 0, 0);
    dessiner();
  }

  function animer(maintenant) {
    const intervalle = derniereImage ? Math.min(maintenant - derniereImage, 50) : 16;
    derniereImage = maintenant;
    temps += intervalle;
    dessiner();
    image = requestAnimationFrame(animer);
  }

  function reglerAnimation(active) {
    cancelAnimationFrame(image);
    anime = active;
    derniereImage = 0;
    bouton.textContent = active ? 'Mettre les vagues en pause' : 'Animer les vagues';
    if (active) image = requestAnimationFrame(animer);
  }

  bouton.addEventListener('click', () => reglerAnimation(!anime));
  mouvementReduit.addEventListener('change', evenement => reglerAnimation(!evenement.matches));
  new ResizeObserver(redimensionner).observe(canvas);
  redimensionner();
  document.body.classList.add('vagues-initialisees');
  bouton.hidden = false;
  reglerAnimation(!mouvementReduit.matches);
})();
