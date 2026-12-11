@extends('layouts.panel')
@section('body')
@if(session('staff.idrole') !== 4)
<nav class="staff-nav" aria-label="Menu pengelola">
    <div class="wrap staff-links">
        @foreach([
            'staff.dashboard' => 'Ringkasan',
            'staff.products' => 'Produk',
            'staff.orders' => 'Pesanan web',
            'staff.sales' => 'Penjualan',
            'staff.access' => 'Stok digital',
            'staff.procurement' => 'Pengadaan',
            'staff.receipts' => 'Penerimaan',
            'staff.returns' => 'Retur',
            'staff.stock' => 'Kartu Stok',
        ] as $staffRoute => $label)
            <a @class(['active' => request()->routeIs($staffRoute, $staffRoute . '.*')])
                href="{{ route($staffRoute) }}">{{ $label }}</a>
        @endforeach
    </div>
</nav>
@endif
<main class="staff-main"><div class="wrap">
    @include('partials.feedback')
    @yield('content')
</div></main>
@endsection
