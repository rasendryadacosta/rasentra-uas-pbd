@extends('layouts.staff')
@section('title', 'Pengadaan')
@section('content')
<div class="page-heading">
    <div><h1>Pengadaan</h1><p>Catat pesanan barang ke pemasok sebelum membuat penerimaan.</p></div>
</div>
<section class="panel">
    <h2>Buat pengadaan</h2>
    @if(count($vendors) && count($products))
        <form action="{{ route('staff.procurement.store') }}" method="post" data-line-form>
            @csrf
            <label class="field"><span>Pemasok</span>
                <select name="idvendor" required>
                    <option value="">Pilih pemasok</option>
                    @foreach($vendors as $vendor)
                        <option value="{{ $vendor->idvendor }}" @selected((string) old('idvendor') === (string) $vendor->idvendor)>{{ $vendor->nama_vendor }}</option>
                    @endforeach
                </select>
            </label>
            @include('staff.partials.item-fields', ['name' => 'items', 'mode' => 'order'])
            <div class="form-actions"><button class="button" type="submit">Simpan pengadaan</button></div>
        </form>
    @else
        <p class="empty-state">Pengadaan memerlukan pemasok dan barang aktif.</p>
    @endif
</section>
<section class="panel">
    <h2>Riwayat pengadaan</h2>
    @if(count($orders))
        <div class="table-scroll"><table class="data-table">
            <thead><tr><th scope="col">No.</th><th scope="col">Waktu</th><th scope="col">Pemasok</th><th scope="col">Status</th><th scope="col" class="num">Total</th></tr></thead>
            <tbody>
            @foreach($orders as $order)
                <tr>
                    <td><a href="{{ route('staff.procurement.show', $order->idpengadaan) }}">#{{ $order->idpengadaan }}</a></td>
                    <td>{{ $order->waktu }}</td><td>{{ $order->nama_vendor }}</td><td><span class="status">{{ ['D' => 'Draft', 'P' => 'Menunggu penerimaan', 'S' => 'Diterima'][$order->status] ?? $order->status }}</span></td>
                    <td class="num">Rp{{ number_format($order->total_nilai, 0, ',', '.') }}</td>
                </tr>
            @endforeach
            </tbody>
        </table></div>
    @else
        <p class="empty-state">Belum ada pengadaan.</p>
    @endif
</section>
@endsection
