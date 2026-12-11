@extends('layouts.staff')
@section('title', 'Penerimaan')
@section('content')
<div class="page-heading">
    <div><h1>Penerimaan</h1><p>Buat draft dari pesanan, cek jumlah lisensi, lalu sahkan stok masuk.</p></div>
</div>
<section class="panel">
    <h2>Buat draft penerimaan</h2>
    @if(count($orders))
        <form action="{{ route('staff.receipts.store') }}" method="post">
            @csrf
            <label class="field"><span>Pengadaan</span>
                <select name="idpengadaan" required>
                    <option value="">Pilih pengadaan</option>
                    @foreach($orders as $order)
                        <option value="{{ $order->idpengadaan }}" @selected((string) old('idpengadaan') === (string) $order->idpengadaan)>#{{ $order->idpengadaan }} · {{ $order->nama_vendor }}</option>
                    @endforeach
                </select>
            </label>
            <div class="form-actions"><button class="button" type="submit">Buat draft</button></div>
        </form>
    @else
        <p class="empty-state">Tidak ada pengadaan yang menunggu penerimaan.</p>
    @endif
</section>
<section class="panel">
    <h2>Riwayat penerimaan</h2>
    @if(count($receipts))
        <div class="table-scroll"><table class="data-table">
            <thead><tr><th scope="col">No.</th><th scope="col">Pengadaan</th><th scope="col">Pemasok</th><th scope="col">Waktu</th><th scope="col">Status</th></tr></thead>
            <tbody>
            @foreach($receipts as $receipt)
                <tr>
                    <td><a href="{{ route('staff.receipts.show', $receipt->idpenerimaan) }}">#{{ $receipt->idpenerimaan }}</a></td>
                    <td><a href="{{ route('staff.procurement.show', $receipt->idpengadaan) }}">#{{ $receipt->idpengadaan }}</a></td>
                    <td>{{ $receipt->nama_vendor }}</td><td>{{ $receipt->waktu }}</td>
                    <td><span @class(['status','good' => $receipt->status === 'S','draft' => $receipt->status === 'D'])>{{ $receipt->status === 'S' ? 'Sah' : 'Draft' }}</span></td>
                </tr>
            @endforeach
            </tbody>
        </table></div>
    @else
        <p class="empty-state">Belum ada penerimaan.</p>
    @endif
</section>
@endsection
