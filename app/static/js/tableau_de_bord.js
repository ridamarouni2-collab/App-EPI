/* Graphiques du tableau de bord (Chart.js). */
(function () {
  var d = JSON.parse(document.getElementById('donnees').textContent);
  var BLEU = '#257de0', ORANGE = '#f47230', TEXTE = '#4a5568', GRILLE = '#e8ecf2';
  var fmt = function (v) { return Number(v).toLocaleString('fr-FR', { maximumFractionDigits: 1 }) + ' kg'; };

  Chart.defaults.font.family = getComputedStyle(document.body).fontFamily;
  Chart.defaults.color = TEXTE;
  Chart.defaults.plugins.tooltip.callbacks.label = function (c) { return ' ' + fmt(c.raw); };

  function axes(horizontal) {
    var val = { beginAtZero: true, grid: { color: GRILLE }, border: { display: false },
                ticks: { callback: function (v) { return Number(v).toLocaleString('fr-FR'); } } };
    var cat = { grid: { display: false }, border: { color: GRILLE } };
    return horizontal ? { x: val, y: cat } : { x: cat, y: val };
  }
  function barres(id, labels, data, horizontal) {
    new Chart(document.getElementById(id), {
      type: 'bar',
      data: { labels: labels, datasets: [{ data: data, backgroundColor: BLEU, borderRadius: 4, borderSkipped: 'start',
        maxBarThickness: horizontal ? 18 : 28 }] },
      options: { indexAxis: horizontal ? 'y' : 'x', maintainAspectRatio: false, plugins: { legend: { display: false } },
                 scales: axes(horizontal) }
    });
  }

  barres('ch-mois', d.mois, d.par_mois, false);
  barres('ch-type', d.par_type.map(function (t) { return t.libelle; }), d.par_type.map(function (t) { return t.total; }), true);
  barres('ch-prest', d.top_prestataires.map(function (p) { return p.nom; }), d.top_prestataires.map(function (p) { return p.kg; }), true);

  new Chart(document.getElementById('ch-cat'), {
    type: 'doughnut',
    data: { labels: ['Non dangereux', 'Dangereux'],
            datasets: [{ data: [d.non_dangereux_kg, d.dangereux_kg], backgroundColor: [BLEU, ORANGE],
                         borderColor: '#ffffff', borderWidth: 2 }] },
    options: { maintainAspectRatio: false, cutout: '62%',
               plugins: { legend: { position: 'bottom', labels: { usePointStyle: true, pointStyle: 'rectRounded',
                 generateLabels: function (chart) {
                   var tot = d.non_dangereux_kg + d.dangereux_kg || 1;
                   return Chart.overrides.doughnut.plugins.legend.labels.generateLabels(chart).map(function (l, i) {
                     var v = chart.data.datasets[0].data[i];
                     l.text = l.text + ' — ' + fmt(v) + ' (' + Math.round(100 * v / tot) + ' %)';
                     return l;
                   });
                 } } } } }
  });
})();
