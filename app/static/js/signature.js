/* Zones de signature au doigt ou à la souris (sans bibliothèque externe). */
(function () {
  function initialiser(bloc) {
    var canvas = bloc.querySelector('.sig-canvas');
    var champ = bloc.querySelector('.sig-data');
    var aide = bloc.querySelector('.sig-placeholder');
    var ctx = canvas.getContext('2d');
    var dessine = false, encre = false, dernier = null;

    function reinitialiser() {
      ctx.fillStyle = '#ffffff';
      ctx.fillRect(0, 0, canvas.width, canvas.height);
      ctx.strokeStyle = '#0b2a5b';
      ctx.lineWidth = 3.2;
      ctx.lineCap = 'round';
      ctx.lineJoin = 'round';
      encre = false;
      champ.value = '';
      if (aide) aide.hidden = false;
    }
    function point(e) {
      var r = canvas.getBoundingClientRect();
      return { x: (e.clientX - r.left) * canvas.width / r.width, y: (e.clientY - r.top) * canvas.height / r.height };
    }
    canvas.addEventListener('pointerdown', function (e) {
      e.preventDefault();
      canvas.setPointerCapture(e.pointerId);
      dessine = true;
      dernier = point(e);
      ctx.beginPath();
      ctx.arc(dernier.x, dernier.y, 1.4, 0, Math.PI * 2);
      ctx.fillStyle = '#0b2a5b';
      ctx.fill();
      if (aide) aide.hidden = true;
    });
    canvas.addEventListener('pointermove', function (e) {
      if (!dessine) return;
      e.preventDefault();
      var p = point(e);
      ctx.beginPath();
      ctx.moveTo(dernier.x, dernier.y);
      ctx.lineTo(p.x, p.y);
      ctx.stroke();
      dernier = p;
      encre = true;
    });
    function fin() {
      if (!dessine) return;
      dessine = false;
      if (encre) champ.value = canvas.toDataURL('image/png');
    }
    canvas.addEventListener('pointerup', fin);
    canvas.addEventListener('pointercancel', fin);
    bloc.querySelector('.sig-effacer').addEventListener('click', reinitialiser);
    reinitialiser();
  }

  document.querySelectorAll('.sig-bloc').forEach(initialiser);

  document.querySelectorAll('form.form-sig').forEach(function (form) {
    form.addEventListener('submit', function (e) {
      var manquantes = [];
      form.querySelectorAll('.sig-bloc').forEach(function (bloc) {
        if (!bloc.querySelector('.sig-data').value) manquantes.push(bloc.querySelector('.sig-titre').textContent);
      });
      if (manquantes.length) {
        e.preventDefault();
        alert('Signature manquante : ' + manquantes.join(', '));
      }
    });
  });
})();
