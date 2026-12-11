@extends('layouts.panel')
@section('title', 'Masuk penjual dan petugas')
@section('body')
<main class="login-main">
    <section class="panel login-card">
        <div class="eyebrow">Penjual dan petugas</div>
        <h1>Masuk ke panel</h1>
        <p class="muted">Gunakan akun pengelola tokomu.</p>
        @include('partials.feedback')
        <form action="{{ route('login.store') }}" method="post">
            @csrf
            <div class="fields">
                <label class="field"><span>Nama pengguna</span><input name="username" value="{{ old('username') }}" autocomplete="username" maxlength="45" required></label>
                <label class="field"><span>Kata sandi</span><input name="password" type="password" autocomplete="current-password" required></label>
            </div>
            <div class="form-actions"><button class="button" type="submit">Masuk</button></div>
        </form>
        <a class="login-alt" href="{{ route('buyer.login') }}">Masuk sebagai pembeli</a>
    </section>
</main>
@endsection
