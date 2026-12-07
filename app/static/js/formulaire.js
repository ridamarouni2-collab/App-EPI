/* Formulaire du bon : total automatique, lignes dangereuses, infos prestataire. */
(function () {
  var form = document.getElementById('form-bon');
  if (!form) return;
  var lignes = form.querySelectorAll('.ligne-dechet');
  var selectPrest = document.getElementById('prestataire');
  var alerte = document.getElementById('alerte-prestataire');

  function nombre(v) { var n = parseFloat(String(v).replace(',', '.')); return isNaN(n) ? 0 : n; }

  function maj() {
    var total = 0, dangereux = false;
    lignes.forEach(function (tr) {
      var coche = tr.querySelector('.coche').checked;
      tr.classList.toggle('ligne-inactive', !coche);
      if (coche) {
        total += nombre(tr.querySelector('.poids').value);
        if (tr.dataset.dangereux === '1') dangereux = true;
      }
    });
    document.getElementById('total').textContent = total.toLocaleString('fr-FR', { maximumFractionDigits: 1 });
    document.getElementById('bloc-bordereau').classList.toggle('champ-requis', dangereux);

    // Contrôle en direct (le serveur refait toujours le contrôle)
    var opt = selectPrest.options[selectPrest.selectedIndex];
    var msgs = [];
    if (dangereux && opt && opt.value) {
      if (opt.dataset.dangereux !== '1') msgs.push('« ' + opt.dataset.nom + ' » n\'est pas autorisé pour les déchets dangereux.');
      var exp = opt.dataset.expiration;
      var auj = new Date().toISOString().slice(0, 10);
      if (!exp) msgs.push('L\'autorisation de « ' + opt.dataset.nom + ' » n\'a pas de date de validité.');
      else if (exp < auj) msgs.push('L\'autorisation de « ' + opt.dataset.nom + ' » a expiré le ' + exp.split('-').reverse().join('/') + '.');
    }
    alerte.hidden = !msgs.length;
    alerte.textContent = msgs.length ? '⛔ Ce bon sera bloqué : ' + msgs.join(' ') : '';
  }

  lignes.forEach(function (tr) {
    tr.querySelectorAll('input:not(.coche)').forEach(function (inp) {
      inp.addEventListener('input', function () {
        if (inp.value !== '') tr.querySelector('.coche').checked = true;
        maj();
      });
    });
    tr.querySelector('.coche').addEventListener('change', maj);
  });

  selectPrest.addEventListener('change', function () {
    var opt = selectPrest.options[selectPrest.selectedIndex];
    document.getElementById('autorisation').value = opt && opt.value ? opt.dataset.autorisation : '';
    document.getElementById('transporteur').placeholder = opt && opt.value ? opt.dataset.nom : 'Par défaut : le prestataire';
    maj();
  });
  maj();
})();
