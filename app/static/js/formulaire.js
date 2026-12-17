/* Formulaire du bon : total automatique, lignes dangereuses, infos prestataire. */
(function () {
  var form = document.getElementById('form-bon');
  if (!form) return;
  var lignes = form.querySelectorAll('.ligne-dechet');
  var selectPrest = document.getElementById('prestataire');
  var alerte = document.getElementById('alerte-prestataire');

  // Même règle que le serveur (app/services/vehicules.py)
  var LETTRES = {'أ':'A','ا':'A','إ':'A','آ':'A','ب':'B','د':'D','ه':'H','ة':'H','و':'W','ط':'T','ت':'T','ج':'J','ي':'Y','ى':'Y',
                 'م':'M','ك':'K','ق':'Q','ف':'F','ل':'L','ن':'N','ر':'R','س':'S','ص':'S','ع':'E','ح':'H','ز':'Z','ش':'CH'};
  function normaliserImmat(t) {
    t = String(t || '').replace(/[٠-٩]/g, function (c) { return c.charCodeAt(0) - 0x660; })
                       .replace(/[۰-۹]/g, function (c) { return c.charCodeAt(0) - 0x6F0; });
    t = Array.from(t).map(function (c) { return LETTRES[c] || c; }).join('').toUpperCase();
    var b = t.match(/[0-9]+|[A-Z]+/g) || [];
    if (b.length === 3 && /^[0-9]+$/.test(b[0]) && /^[A-Z]+$/.test(b[1]) && /^[0-9]+$/.test(b[2]) && b[0].length <= 2 && b[2].length > 2)
      b = [b[2], b[1], b[0]];
    return b.join('');
  }
  function afficherEtat(el, etat, titre, detail) {
    el.hidden = false; el.className = 'vehicule vehicule-' + etat;
    el.innerHTML = ''; el.appendChild(document.createTextNode(titre + ' '));
    var s = document.createElement('small'); s.textContent = detail; el.appendChild(s);
  }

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
    document.getElementById('total').textContent = total.toLocaleString('fr-FR', { maximumFractionDigits: 3 });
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
    // Véhicule autorisé ? (vert / rouge)
    var etat = document.getElementById('etat-vehicule');
    var immat = normaliserImmat(document.getElementById('immatriculation').value);
    var liste = opt && opt.value ? JSON.parse(opt.dataset.vehicules || '[]') : [];
    // Contrôle uniquement pour les déchets dangereux (DD) ; autres déchets : tout véhicule accepté
    if (!dangereux || !immat || !opt || !opt.value) { etat.hidden = true; }
    else if (!liste.length) {
      afficherEtat(etat, 'nok', '⛔ Véhicule non vérifiable', 'Aucun véhicule autorisé n\'est enregistré pour « ' + opt.dataset.nom + ' » : ajoutez ceux de son autorisation.');
      msgs.push('Aucun véhicule autorisé enregistré pour ce prestataire.');
    } else {
      var v = liste.find(function (x) { return x[0] === immat; });
      if (v) afficherEtat(etat, 'ok', '✅ Véhicule autorisé', (v[2] || v[1]) + ' — ' + opt.dataset.nom);
      else {
        afficherEtat(etat, 'nok', '⛔ Véhicule NON autorisé', 'Absent de l\'autorisation de « ' + opt.dataset.nom + ' » (véhicules : '
          + liste.map(function (x) { return '\u202d' + x[1] + '\u202c'; }).join(', ') + ').');
        msgs.push('Le véhicule ne figure pas sur l\'autorisation du prestataire.');
      }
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

  document.getElementById('immatriculation').addEventListener('input', maj);
  selectPrest.addEventListener('change', function () {
    var opt = selectPrest.options[selectPrest.selectedIndex];
    document.getElementById('autorisation').value = opt && opt.value ? opt.dataset.autorisation : '';
    document.getElementById('transporteur').placeholder = opt && opt.value ? opt.dataset.nom : 'Par défaut : le prestataire';
    maj();
  });
  maj();
})();
