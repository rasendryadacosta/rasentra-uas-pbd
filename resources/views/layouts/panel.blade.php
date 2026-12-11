<!doctype html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width,initial-scale=1">
    <title>@yield('title', 'Panel') · Rasentra</title>
    <link rel="icon" href="{{ asset('store/r.svg') }}" type="image/svg+xml">
    <link rel="preload" as="font" href="{{ asset('fonts/inter.woff2') }}" type="font/woff2" crossorigin>
    <link rel="stylesheet" href="{{ asset('css/panel.css') }}">
</head>
<body>
<header class="site-header">
    <div class="wrap nav">
        <a class="brand" href="{{ route('catalog') }}" aria-label="Rasentra, beranda">
            <img src="{{ asset('store/r.svg') }}" width="34" height="34" alt="">
            <span>Rasentra</span>
        </a>
        <nav class="nav-links" aria-label="Navigasi utama">
            <a href="{{ route('catalog') }}">Katalog</a>
            @if(session('staff.iduser'))
                @if(session('staff.idrole') === 4)
                    <a href="{{ route('staff.sales') }}">Kasir</a>
                @else
                    <a href="{{ route('staff.dashboard') }}">Pengelola</a>
                @endif
                <form action="{{ route('logout') }}" method="post">
                    @csrf
                    <button class="nav-outline" type="submit">Keluar</button>
                </form>
            @endif
        </nav>
    </div>
</header>
@yield('body')
@stack('scripts')
</body>
</html>
