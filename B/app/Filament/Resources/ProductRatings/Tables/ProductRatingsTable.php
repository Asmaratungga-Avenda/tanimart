<?php

namespace App\Filament\Resources\ProductRatings\Tables;

use App\Models\ProductRating;
use Filament\Actions\Action;
use Filament\Forms\Components\Textarea;
use Filament\Notifications\Notification;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;

class ProductRatingsTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('product.nama')
                    ->label('Produk')
                    ->searchable()
                    ->limit(35)
                    ->weight('bold'),
                TextColumn::make('user.name')
                    ->label('Pelanggan')
                    ->placeholder('-')
                    ->searchable(),
                TextColumn::make('rating')
                    ->label('Rating')
                    ->formatStateUsing(fn ($state): string => str_repeat('★', (int) $state).' '.(int) $state.'/5')
                    ->sortable(),
                TextColumn::make('ulasan')
                    ->label('Ulasan Pelanggan')
                    ->limit(90)
                    ->placeholder('Tanpa ulasan')
                    ->wrap(),
                TextColumn::make('balasan_admin')
                    ->label('Balasan Admin')
                    ->limit(90)
                    ->placeholder('Belum dibalas')
                    ->wrap(),
                TextColumn::make('dibalas_at')
                    ->label('Dibalas Pada')
                    ->dateTime('d M Y, H:i')
                    ->placeholder('-')
                    ->sortable(),
            ])
            ->defaultSort('updated_at', 'desc')
            ->filters([
                SelectFilter::make('rating')
                    ->label('Jumlah Bintang')
                    ->options([
                        5 => '5 Bintang',
                        4 => '4 Bintang',
                        3 => '3 Bintang',
                        2 => '2 Bintang',
                        1 => '1 Bintang',
                    ]),
            ])
            ->recordActions([
                Action::make('balasUlasan')
                    ->label(fn (ProductRating $record): string => filled($record->balasan_admin) ? 'Ubah Balasan' : 'Balas Ulasan')
                    ->icon('heroicon-o-chat-bubble-left-right')
                    ->color('primary')
                    ->modalHeading('Balas Ulasan Pelanggan')
                    ->modalDescription(fn (ProductRating $record): string => trim(($record->user?->name ?? 'Pelanggan').' memberi '.$record->rating.'/5 bintang: '.($record->ulasan ?: 'Tanpa ulasan')))
                    ->schema([
                        Textarea::make('balasan_admin')
                            ->label('Balasan Admin')
                            ->required()
                            ->maxLength(1000)
                            ->rows(4)
                            ->default(fn (ProductRating $record): ?string => $record->balasan_admin),
                    ])
                    ->action(function (ProductRating $record, array $data): void {
                        $reply = trim((string) ($data['balasan_admin'] ?? ''));
                        if ($reply === '') {
                            Notification::make()->title('Balasan admin wajib diisi.')->danger()->send();

                            return;
                        }

                        $record->update([
                            'balasan_admin' => $reply,
                            'dibalas_at' => now(),
                            'dibalas_oleh' => auth()->id(),
                        ]);

                        Notification::make()->title('Balasan ulasan berhasil disimpan.')->success()->send();
                    }),
                Action::make('hapusBalasan')
                    ->label('Hapus Balasan')
                    ->icon('heroicon-o-trash')
                    ->color('danger')
                    ->requiresConfirmation()
                    ->modalHeading('Hapus Balasan Ulasan?')
                    ->visible(fn (ProductRating $record): bool => filled($record->balasan_admin))
                    ->action(function (ProductRating $record): void {
                        $record->update([
                            'balasan_admin' => null,
                            'dibalas_at' => null,
                            'dibalas_oleh' => null,
                        ]);

                        Notification::make()->title('Balasan ulasan dihapus.')->success()->send();
                    }),
            ])
            ->toolbarActions([]);
    }
}
