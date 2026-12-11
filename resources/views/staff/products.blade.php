@extends('layouts.staff')
@section('title', 'Produk')
@section('content')
@php
    $editId = request()->integer('edit');
    $editing = collect($products)->first(static fn ($product) => (int) $product->idbarang === $editId);
@endphp
<div class="page-heading">
    <div><div class="eyebrow">Data master</div><h1>Produk</h1><p>Atur harga dasar dan cara pengiriman tiap produk.</p></div>
    @if($editing)<a class="button secondary" href="{{ route('staff.products') }}">Tambah produk</a>@endif
</div>
<div class="two-col">
    <section class="panel" id="form-produk">
        <h2>{{ $editing ? 'Edit produk' : 'Tambah produk' }}</h2>
        <form method="post" action="{{ $editing ? route('staff.products.update', $editing->idbarang) : route('staff.products.store') }}">
            @csrf
            @if($editing)
                @method('PUT')
                <input type="hidden" name="revisi" value="{{ $editing->revisi }}">
            @endif
            <div class="fields">
                <label class="field"><span>Nama produk</span><input name="nama" maxlength="45" required value="{{ old('nama', $editing->nama ?? '') }}" placeholder="Misalnya, Editing Premium 30 Hari"></label>
                <label class="field"><span>Deskripsi</span><textarea name="deskripsi" maxlength="500" required>{{ old('deskripsi', $editing->deskripsi ?? '') }}</textarea></label>
                <label class="field">
                    <span>Pengiriman</span>
                    <select name="pengiriman" required>
                        <option value="">Pilih cara pengiriman</option>
                        @foreach($delivery as $key => $label)
                            <option value="{{ $key }}" @selected(old('pengiriman', $editing->pengiriman ?? '') === $key)>{{ $label }}</option>
                        @endforeach
                    </select>
                </label>
                <label class="field">
                    <span>Kategori</span>
                    <select name="jenis" required>
                        <option value="">Pilih kategori</option>
                        @foreach($categories as $code => $category)
                            <option value="{{ $code }}" @selected(old('jenis', $editing->jenis ?? '') === $code)>{{ $category }}</option>
                        @endforeach
                    </select>
                </label>
                <label class="field">
                    <span>Satuan</span>
                    <select name="idsatuan" required>
                        <option value="">Pilih satuan</option>
                        @foreach($units as $unit)
                            <option value="{{ $unit->idsatuan }}" @selected((string) old('idsatuan', $editing->idsatuan ?? '') === (string) $unit->idsatuan)>{{ $unit->nama_satuan }}</option>
                        @endforeach
                    </select>
                </label>
                <label class="field"><span>Harga dasar (Rp)</span><input name="harga" type="number" min="0" max="2147483647" step="1" required value="{{ old('_method') === 'PATCH' ? ($editing->harga ?? '') : old('harga', $editing->harga ?? '') }}"></label>
                <label class="field">
                    <span>Status</span>
                    <select name="status" required>
                        <option value="1" @selected((string) old('status', $editing->status ?? 1) === '1')>Aktif</option>
                        <option value="0" @selected((string) old('status', $editing->status ?? 1) === '0')>Nonaktif</option>
                    </select>
                </label>
            </div>
            <div class="form-actions">
                <button class="button" type="submit">{{ $editing ? 'Simpan perubahan' : 'Tambah produk' }}</button>
                @if($editing)<a class="button secondary" href="{{ route('staff.products') }}">Batal</a>@endif
            </div>
        </form>
    </section>
    <section class="panel">
        <h2>Daftar produk</h2>
        @if(count($products))
            <div class="table-scroll">
                <table class="data-table products-table">
                    <thead><tr><th scope="col">Nama</th><th scope="col">Kategori</th><th scope="col" class="num">Harga dasar</th><th scope="col" class="num">Stok</th><th scope="col">Status</th><th scope="col">Aksi</th></tr></thead>
                    <tbody>
                        @foreach($products as $product)
                            <tr>
                                <td class="wrap-cell">@if($product->status)<a href="{{ route('product', $product->idbarang) }}">{{ $product->nama }}</a>@else<strong>{{ $product->nama }}</strong>@endif</td>
                                <td>{{ $categories[$product->jenis] ?? $product->jenis }}<br><small class="muted">{{ $delivery[$product->pengiriman] }}</small></td>
                                <td class="num">
                                    Rp{{ number_format($product->harga, 0, ',', '.') }}
                                    <details class="price-edit" @if(old('_method') === 'PATCH' && old('revisi') === $product->revisi) open @endif>
                                        <summary>Ubah harga</summary>
                                        <form action="{{ route('staff.products.update', $product->idbarang) }}" method="post">
                                            @csrf @method('PATCH')
                                            <input type="hidden" name="revisi" value="{{ $product->revisi }}">
                                            <label class="field">
                                                <span>Harga baru (Rp)</span>
                                                <input type="number" name="harga" min="0" max="2147483647" step="1"
                                                    value="{{ old('_method') === 'PATCH' && old('revisi') === $product->revisi ? old('harga') : $product->harga }}"
                                                    aria-label="Harga baru {{ $product->nama }}" required>
                                            </label>
                                            <button class="button tiny" type="submit">Simpan harga</button>
                                        </form>
                                    </details>
                                </td>
                                <td class="num">{{ $product->pengiriman === 'konsultasi' ? '—' : $product->stok }}</td>
                                <td><span @class(['status','good' => $product->status])>{{ $product->status ? 'Aktif' : 'Nonaktif' }}</span></td>
                                <td>
                                    <div class="button-row">
                                        <a class="button secondary tiny" href="{{ route('staff.products', ['edit' => $product->idbarang]) }}#form-produk">Edit</a>
                                        <form class="form-inline" method="post" action="{{ route('staff.products.destroy', $product->idbarang) }}" onsubmit="return confirm('Hapus produk ini?')">
                                            @csrf @method('DELETE')
                                            <button class="button danger tiny" type="submit">Hapus</button>
                                        </form>
                                    </div>
                                </td>
                            </tr>
                        @endforeach
                    </tbody>
                </table>
            </div>
        @else
            <p class="empty-state">Belum ada produk.</p>
        @endif
    </section>
</div>
@endsection
