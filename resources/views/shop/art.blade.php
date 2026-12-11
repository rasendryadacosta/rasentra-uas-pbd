@php
    $art = match (true) {
        str_contains(strtolower($product->nama), 'koding') => 'code',
        str_contains(strtolower($product->nama), 'cloud') => 'cloud',
        str_contains(strtolower($product->nama), 'editing') => 'edit',
        str_contains(strtolower($product->nama), 'ui/ux') => 'ux',
        default => match ($product->jenis) {
            'A'=>'ai', 'D'=>'design', 'E'=>'book', 'R'=>'meet', default=>'office'
        }
    };
@endphp
<div class="art art-{{ $art }}" aria-hidden="true">
    <div class="art-tile">
        <svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
            @switch($art)
                @case('ai')
                    <g stroke="currentColor" stroke-width="4" stroke-linejoin="round">
                        @foreach([0,60,120,180,240,300] as $angle)
                            <path d="M32 22 45 30V16a12 12 0 0 0-22-5L15 25" transform="rotate({{ $angle }} 32 32)"/>
                        @endforeach
                    </g>
                    @break
                @case('edit')
                    <g stroke="currentColor" stroke-width="6" stroke-linejoin="round" stroke-linecap="round">
                        <path d="M8 14h42a4 4 0 0 1 4 4v2L10 46v1a3 3 0 0 0 3 3h43M56 8 10 35V20l46 31"/>
                    </g>
                    @break
                @case('meet')
                    <path fill="currentColor" d="M4 16h27a10 10 0 0 1 10 10v22H14A10 10 0 0 1 4 38zm41 10 15-10v32L45 38z"/>
                    @break
                @case('office')
                    <path fill="#ff593c" d="M5 5h25v25H5z"/><path fill="#8cca38" d="M34 5h25v25H34z"/>
                    <path fill="#15a4e0" d="M5 34h25v25H5z"/><path fill="#ffbc18" d="M34 34h25v25H34z"/>
                    @break
                @case('design')
                    <path d="M43 24c8-13 2-20-10-14C21 16 6 42 19 51c8 6 24 0 33-14" stroke="currentColor" stroke-width="8" stroke-linecap="round"/>
                    @break
                @case('code')
                    <path d="m18 19-13 13 13 13m28-26 13 13-13 13M39 8 25 56" stroke="currentColor" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>
                    @break
                @case('book')
                    <path d="M5 13c10-4 18-2 27 5 9-7 17-9 27-5v36c-10-4-18-2-27 5-9-7-17-9-27-5zM32 18v36" stroke="currentColor" stroke-width="4.5" stroke-linejoin="round"/>
                    @break
                @case('cloud')
                    <path d="M17 49a13 13 0 1 1 0-26 17 17 0 0 1 33 4 11 11 0 0 1-2 22z" fill="currentColor"/>
                    @break
                @default
                    <rect x="12" y="4" width="39" height="19" rx="9.5" fill="#ff766a"/><path d="M12 13.5A9.5 9.5 0 0 1 21.5 4H32v19H21.5a9.5 9.5 0 0 1-9.5-9.5" fill="#ff4c2f"/>
                    <path d="M12 32.5a9.5 9.5 0 0 1 9.5-9.5H32v19H21.5a9.5 9.5 0 0 1-9.5-9.5" fill="#a776ff"/><circle cx="41.5" cy="32.5" r="9.5" fill="#3fc8ff"/>
                    <path d="M12 51.5a9.5 9.5 0 0 1 9.5-9.5H32v9a10 10 0 0 1-20 .5" fill="#16ce99"/>
            @endswitch
        </svg>
    </div>
</div>
