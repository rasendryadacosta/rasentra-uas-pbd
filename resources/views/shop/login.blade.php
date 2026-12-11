@extends('layouts.store')
@section('title', 'Akun pembeli')
@section('content')
@php($register = request('daftar') || old('mode') === 'daftar')
<div class="auth">
    <div class="sheet">
        <h1>{{ $register ? 'Buat akun' : 'Masuk ke Rasentra' }}</h1>
        <p class="muted">{{ $token ? 'Gunakan email yang tercantum pada struk pembelian.' : 'Kelola riwayat dan akses produk digitalmu.' }}</p>
        <form action="{{ $register ? route('buyer.register') : route('buyer.auth') }}" method="post" class="stack">
            @csrf
            <input type="hidden" name="mode" value="{{ $register ? 'daftar' : 'masuk' }}">
            @if($token)<input type="hidden" name="token" value="{{ $token }}">@endif
            @if($register)
                <label class="field">Nama pengguna<input name="username" value="{{ old('username') }}" maxlength="45" autocomplete="username" required></label>
            @endif
            <label class="field">Email<input type="email" name="{{ $register ? 'email' : 'username' }}" placeholder="nama@email.com" value="{{ old($register ? 'email' : 'username') }}" maxlength="190" autocomplete="email" required></label>
            <label class="field">Kata sandi<input type="password" name="password" autocomplete="{{ $register ? 'new-password' : 'current-password' }}" @if($register) minlength="8" placeholder="Minimal 8 karakter" @endif required></label>
            @if($register)
                <label class="field">Ulangi kata sandi<input type="password" name="password_confirmation" minlength="8" autocomplete="new-password" required></label>
            @endif
            <button class="btn full">{{ $register ? 'Daftar' : 'Masuk' }}</button>
        </form>
        <p class="center">{{ $register ? 'Sudah punya akun?' : 'Belum punya akun?' }}
            <a class="link" href="{{ route('buyer.login', array_filter(['daftar'=>$register ? null : 1, 'token'=>$token])) }}">{{ $register ? 'Masuk' : 'Daftar' }}</a>
        </p>
    </div>
    <a class="link" href="{{ route('login') }}">Masuk sebagai penjual atau petugas</a>
</div>
@endsection
