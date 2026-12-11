<!doctype html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width,initial-scale=1">
    <meta name="theme-color" content="#0b382c">
    <meta name="referrer" content="no-referrer">
    <title>@yield('title', 'Toko produk digital') · Rasentra</title>
    <link rel="icon" href="{{ asset('store/r.svg') }}" type="image/svg+xml">
    <link rel="preload" href="{{ asset('fonts/inter.woff2') }}" as="font" type="font/woff2" crossorigin>
    <link rel="stylesheet" href="{{ asset('css/store.css') }}">
</head>
<body>
@include('shop.icons')
<a class="skip" href="#utama">Lewati navigasi</a>
<header class="topbar">
    <div class="wrap nav">
        <a class="brand" href="{{ route('catalog') }}"><img src="{{ asset('store/r.svg') }}" width="34" height="34" alt="">Rasentra</a>
        <a class="nav-catalog" href="{{ route('catalog') }}#katalog">Katalog</a>
        <form action="{{ route('catalog') }}#katalog" role="search" class="search" method="get">
            <svg class="ico"><use href="#search"/></svg>
            @if(!empty($kind))<input type="hidden" name="jenis" value="{{ $kind }}">@endif
            <input aria-label="Cari produk" name="q" type="search" placeholder="Cari produk atau kategori" value="{{ $q ?? '' }}" maxlength="80">
            <button type="submit" aria-label="Cari"><svg class="ico"><use href="#right"/></svg></button>
        </form>
        <div class="nav-right">
            @php($cartSize = array_sum(session('cart', [])))
            <a class="nav-cart" href="{{ route('cart') }}" aria-label="Keranjang, {{ $cartSize }} item">
                <svg class="ico"><use href="#cart"/></svg>
                @if($cartSize)<span class="count">{{ $cartSize }}</span>@endif
            </a>
            @if(session('buyer.username'))
                <details class="account">
                    <summary><svg class="ico"><use href="#user"/></svg><span>{{ session('buyer.username') }}</span><svg class="ico"><use href="#down"/></svg></summary>
                    <div class="menu">
                        <a href="{{ route('buyer.history') }}">Riwayat pembelian</a>
                        <form method="post" action="{{ route('buyer.logout') }}">@csrf<button>Keluar</button></form>
                    </div>
                </details>
            @elseif(session('staff.idrole') === 4)
                <a href="{{ route('staff.sales') }}" class="btn small">Kasir</a>
            @elseif(session('staff.iduser'))
                <a href="{{ route('staff.dashboard') }}" class="btn small">Panel pengelola</a>
            @else
                <a class="btn small" href="{{ route('buyer.login', isset($order) && $order->status === 'lunas' && !$order->idpembeli ? ['token'=>$order->token] : []) }}">Masuk</a>
            @endif
        </div>
    </div>
</header>
<main class="wrap" id="utama">
    @if(session('success'))
        <div class="flash" role="status">{{ session('success') }}</div>
    @endif
    @if($errors->any())
        <div class="flash error" role="alert">
            @foreach($errors->all() as $error)<div>{{ $error }}</div>@endforeach
        </div>
    @endif
    @yield('content')
</main>
<footer class="foot">
    <div class="wrap">
        <a class="brand" href="{{ route('catalog') }}"><img src="{{ asset('store/r.svg') }}" width="25" height="25" alt="">Rasentra</a>
        <a href="{{ route('catalog') }}#katalog">Katalog</a>
        <a href="{{ session('buyer.username') ? route('buyer.history') : route('buyer.login') }}">Riwayat pembelian</a>
        <a href="{{ route('login') }}">Panel toko</a>
    </div>
</footer>
@stack('scripts')
</body>
</html>
