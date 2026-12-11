@extends('layouts.panel')
@section('title', $shop->nama)
@section('body')
<main class="staff-main"><div class="wrap">
    @include('partials.feedback')
    <div class="page-heading"><div><div class="eyebrow">Toko saya</div><h1>{{ $shop->nama }}</h1></div>
        <a class="button secondary" href="{{ route('catalog', ['toko'=>$shop->idtoko]) }}#katalog">Lihat etalase</a></div>
    <div class="two-col">
        <div class="stack">
            @include('partials.access', ['target' => 'seller.access.store'])
            <section class="panel">
                <h2>Kontak konsultasi</h2>
                <form class="fields" action="{{ route('seller.profile') }}" method="post">@csrf
                    <label class="field"><span>WhatsApp dengan kode negara</span><input type="tel" name="whatsapp" placeholder="628xxxxxxxxxx" maxlength="15" value="{{ $shop->whatsapp }}"></label>
                    <button class="button secondary">Simpan kontak</button>
                </form>
            </section>
        </div>
        <div class="stack">
            <section class="panel">
                <h2>Produk toko</h2>
                <details><summary>Tambah produk</summary>
                    <form action="{{ route('seller.offer') }}" method="post" class="fields">@csrf
                        <label class="field"><span>Nama produk</span><input name="nama" required maxlength="45"></label>
                        <label class="field"><span>Deskripsi</span><textarea name="deskripsi" required maxlength="500"></textarea></label>
                        <div class="fields row">
                            <label class="field"><span>Kategori</span><select name="jenis">@foreach(config('marketplace.categories') as $code=>$category)<option value="{{ $code }}">{{ $category }}</option>@endforeach</select></label>
                            <label class="field"><span>Pengiriman</span><select name="pengiriman">@foreach(['akun'=>'ID dan sandi','tautan'=>'Tautan aktivasi','kode'=>'Kode lisensi','konsultasi'=>'Konsultasi WhatsApp'] as $value=>$label)<option value="{{ $value }}">{{ $label }}</option>@endforeach</select></label>
                        </div>
                        <label class="field"><span>Harga dasar (Rp)</span><input name="harga" type="number" min="1" max="1000000000" required></label>
                        <button class="button">Tambah produk</button>
                    </form>
                </details>
                <div class="table-scroll"><table class="data-table">
                    <thead><tr><th>Produk</th><th>Siap jual</th><th>Harga dasar</th></tr></thead>
                    <tbody>@foreach($products as $p)
                        <tr><td><strong>{{ $p->nama }}</strong><br><small>{{ $p->status ? ucfirst($p->pengiriman) : 'Nonaktif' }}</small></td>
                            <td>{{ $p->pengiriman==='konsultasi' ? '—' : ($p->status ? min($p->stok, $p->siap) : 0) }}</td>
                            <td><details><summary>Rp{{ number_format($p->harga, 0, ',', '.') }} · Edit</summary>
                                <form action="{{ route('seller.edit', $p->idbarang) }}" method="post" class="fields">@csrf @method('PATCH')
                                    <label class="field"><span>Harga dasar</span><input type="number" name="harga" required min="1" max="1000000000" value="{{ $p->harga }}"></label>
                                    <label class="field"><span>Status</span><select name="status"><option value="1" @selected($p->status)>Aktif</option><option value="0" @selected(!$p->status)>Nonaktif</option></select></label>
                                    <button class="button tiny">Simpan</button>
                                </form></details></td></tr>
                    @endforeach</tbody>
                </table></div>
            </section>
            <section class="panel"><h2>Penjualan toko</h2>
                <div class="table-scroll"><table class="data-table"><thead><tr><th>Nota</th><th>Produk</th><th>Jumlah</th><th>Nilai dasar</th></tr></thead>
                    <tbody>@forelse($sales as $line)
                    <tr><td>#{{ $line->idpenjualan }}<br><small>{{ $line->created_at }}</small></td><td>{{ $line->nama_produk }}</td><td>{{ $line->jumlah }}</td><td>Rp{{ number_format($line->harga_dasar * $line->jumlah, 0, ',', '.') }}</td></tr>
                    @empty<tr><td colspan="4">Belum ada penjualan.</td></tr>@endforelse</tbody>
                </table></div>
            </section>
        </div>
    </div>
</div></main>
@endsection
