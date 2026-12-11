@extends('layouts.staff')
@section('title', 'Detail penerimaan')
@section('content')
<div class="page-heading">
    <div><div class="eyebrow">Penerimaan</div><h1>Penerimaan #{{ $receipt->idpenerimaan }}</h1></div>
    <a class="button secondary no-print" href="{{ route('staff.receipts') }}">Kembali</a>
</div>
<section class="panel note-layout">
    <div class="note-meta">
        <span>Pengadaan <strong><a href="{{ route('staff.procurement.show', $receipt->idpengadaan) }}">#{{ $receipt->idpengadaan }}</a></strong></span>
        <span>Pemasok <strong>{{ $receipt->nama_vendor }}</strong></span>
        <span>Waktu <strong>{{ $receipt->waktu }}</strong></span>
        <span @class(['status','good' => $receipt->status === 'S','draft' => $receipt->status === 'D'])>{{ $receipt->status === 'S' ? 'Sah' : 'Draft' }}</span>
    </div>
    @include('staff.partials.item-detail')
    @if($receipt->status === 'D')
        {{-- Pengesahan dilakukan di server. Stok masuk dicatat oleh Trigger MySQL. --}}
        <form class="form-actions" method="post" action="{{ route('staff.receipts.post', $receipt->idpenerimaan) }}">
            @csrf
            <button class="button" type="submit">Sahkan penerimaan</button>
        </form>
    @endif
</section>
@endsection
