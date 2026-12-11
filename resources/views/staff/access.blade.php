@extends('layouts.staff')
@section('title', 'Stok digital')
@section('content')
<div class="page-heading"><div><h1>Stok digital</h1><p>Stok etalase mengikuti jumlah terkecil antara saldo kartu stok dan akses yang siap dikirim.</p></div></div>
<div class="two-col">
    @include('partials.access', ['target' => 'staff.access.store'])
    <section class="panel"><h2>Ketersediaan akses</h2>
        <div class="table-scroll"><table class="data-table"><thead><tr><th>Produk</th><th>Saldo</th><th>Akses</th><th>Siap jual</th></tr></thead>
        <tbody>@foreach($products as $p)
            @continue($p->pengiriman === 'konsultasi')
            <tr><td><strong>{{ $p->nama }}</strong><br><small>{{ $p->nama_toko }}</small></td>
                <td>{{ $p->stok }}</td><td>{{ $p->siap }}</td>
                <td><span @class(['status','good' => min($p->stok, $p->siap)])>{{ $p->status ? min($p->stok, $p->siap) : 0 }}</span></td></tr>
        @endforeach</tbody></table></div>
    </section>
</div>
@endsection
