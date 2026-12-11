@extends('layouts.staff')
@section('title', 'Retur pemasok')
@section('content')
@php($eligibleReceipts = collect($eligible)->unique('idpenerimaan'))
<div class="page-heading">
    <div><h1>Retur pemasok</h1><p>Kembalikan barang dari dokumen penerimaan yang sudah sah.</p></div>
</div>
<section class="panel">
    <h2>Catat retur</h2>
    @if(count($eligible))
        <form action="{{ route('staff.returns.store') }}" method="post" data-line-form>
            @csrf
            <label class="field"><span>Penerimaan</span>
                <select name="idpenerimaan" data-receipt-filter required>
                    <option value="">Pilih penerimaan</option>
                    @foreach($eligibleReceipts as $receipt)
                        <option value="{{ $receipt->idpenerimaan }}" @selected((string) old('idpenerimaan') === (string) $receipt->idpenerimaan)>#{{ $receipt->idpenerimaan }} · {{ $receipt->nama_vendor }}</option>
                    @endforeach
                </select>
            </label>
            @include('staff.partials.item-fields', ['name' => 'items', 'mode' => 'return'])
            <div class="form-actions"><button class="button" type="submit">Simpan retur</button></div>
        </form>
    @else
        <p class="empty-state">Belum ada barang dari penerimaan sah yang bisa diretur.</p>
    @endif
</section>
<section class="panel">
    <h2>Riwayat retur</h2>
    @if(count($returns))
        <div class="table-scroll"><table class="data-table">
            <thead><tr><th scope="col">No.</th><th scope="col">Penerimaan</th><th scope="col">Pemasok</th><th scope="col">Waktu</th><th scope="col" class="num">Jumlah</th></tr></thead>
            <tbody>
            @foreach($returns as $entry)
                <tr>
                    <td>#{{ $entry->idretur }}</td><td><a href="{{ route('staff.receipts.show', $entry->idpenerimaan) }}">#{{ $entry->idpenerimaan }}</a></td>
                    <td>{{ $entry->nama_vendor }}</td><td>{{ $entry->waktu }}</td><td class="num">{{ $entry->jumlah }}</td>
                </tr>
            @endforeach
            </tbody>
        </table></div>
    @else
        <p class="empty-state">Belum ada retur.</p>
    @endif
</section>
@endsection
