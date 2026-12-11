{{-- Kita tampilkan hasil dari server supaya input yang gagal bisa diperbaiki. --}}
@if(session('success'))
    <div class="feedback" role="status">{{ session('success') }}</div>
@endif
@if(session('error') || $errors->any())
    <div class="feedback error" role="alert">
        <strong>{{ session('error') ?: 'Periksa kembali isian berikut.' }}</strong>
        @if($errors->any())
            <ul>
                @foreach($errors->all() as $error)
                    <li>{{ $error }}</li>
                @endforeach
            </ul>
        @endif
    </div>
@endif
