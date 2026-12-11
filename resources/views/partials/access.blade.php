<section class="panel">
    <h2>Tambah akses</h2>
    <form action="{{ route($target) }}" method="post" class="fields" autocomplete="off">
        @csrf
        <label class="field"><span>Produk digital</span>
            <select name="idbarang" required>
                <option value="">Pilih produk</option>
                @foreach($products as $p)
                    @continue($p->pengiriman === 'konsultasi')
                    <option value="{{ $p->idbarang }}" data-kind="{{ $p->pengiriman }}">{{ $p->nama }} · {{ $p->nama_toko }} ({{ $p->pengiriman }})</option>
                @endforeach
            </select>
        </label>
        <label class="field"><span data-label>Data akses</span><textarea required name="akses" rows="3" maxlength="2000" spellcheck="false" placeholder="Satu akses untuk satu pembelian"></textarea></label>
        <small class="muted">Masukkan data paket yang akan dikirim. Jangan masukkan kata sandi pribadi pembeli.</small>
        <button class="button">Simpan akses</button>
    </form>
</section>
@push('scripts')
<script>
const accessProduct = document.querySelector('option[data-kind]')?.parentElement;
if (accessProduct) {
    accessProduct.addEventListener('change', () => {
        const kind = accessProduct.selectedOptions[0].dataset.kind;
        accessProduct.form.querySelector('[data-label]').textContent = ({
            akun: 'ID dan kata sandi paket', kode: 'Kode lisensi', tautan: 'Tautan aktivasi atau undangan HTTPS'
        })[kind] || 'Data akses';
    });
}
</script>
@endpush
