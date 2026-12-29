// Penampil kecil supaya layar desain bisa dibuka di browser tanpa internet.
// Hanya untuk melihat desain. Bukan bagian dari aplikasi Flutter.
class DCLogic {
  state = {};
  setState(ubah) {
    Object.assign(this.state, typeof ubah === 'function' ? ubah(this.state) : ubah);
    this._gambar();
  }
  renderVals() { return {}; }
}
document.head.insertAdjacentHTML('beforeend', '<style>x-dc{display:none}</style>');
document.addEventListener('DOMContentLoaded', () => {
  const asal = document.querySelector('x-dc'), templat = document.createElement('template');
  templat.innerHTML = asal.innerHTML;
  const helm = templat.content.querySelector('helmet');
  if (helm) { helm.querySelectorAll('style').forEach((s) => document.head.append(s)); helm.remove(); }
  const kode = document.querySelector('script[data-dc-script]').textContent;
  const layar = new (new Function('DCLogic', kode + '\nreturn Component;')(DCLogic))();
  const wadah = document.createElement('div');
  asal.replaceWith(wadah);
  const nilai = (jalur, data) => jalur.trim().split('.').reduce((o, k) => (o == null ? o : o[k]), data);
  const teks = (s, data) => s.replace(/{{([^}]*)}}/g, (_, j) => nilai(j, data) ?? '');
  const satu = (s) => (s.match(/^\s*{{([^}]*)}}\s*$/) || [])[1];
  function isi(simpul, induk, data) {
    simpul.childNodes.forEach((n) => {
      if (n.nodeType === 3) return induk.append(teks(n.data, data));
      if (n.nodeType !== 1) return;
      if (n.localName === 'sc-if') { if (nilai(satu(n.getAttribute('value')), data)) isi(n, induk, data); return; }
      if (n.localName === 'sc-for') {
        const nama = n.getAttribute('as');
        (nilai(satu(n.getAttribute('list')), data) || []).forEach((x) => isi(n, induk, { ...data, [nama]: x }));
        return;
      }
      const baru = n.cloneNode(false);
      [...n.attributes].forEach((a) => {
        const jalur = satu(a.value);
        if (a.name.startsWith('on') && jalur) {
          baru.removeAttribute(a.name);
          const kerja = nilai(jalur, data);
          if (typeof kerja === 'function') baru.addEventListener(a.name.slice(2), kerja);
        } else if (a.value.includes('{{')) baru.setAttribute(a.name, teks(a.value, data));
      });
      isi(n, baru, data);
      induk.append(baru);
    });
  }
  layar._gambar = () => { wadah.replaceChildren(); isi(templat.content, wadah, layar.renderVals()); };
  layar._gambar();
});
