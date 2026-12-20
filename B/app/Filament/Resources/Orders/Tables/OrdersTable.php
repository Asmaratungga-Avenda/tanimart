<?php

namespace App\Filament\Resources\Orders\Tables;

use App\Jobs\DeliverOrderSimulation;
use App\Models\AppNotification;
use App\Models\Order;
use Filament\Actions\Action;
use Filament\Actions\ViewAction;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Notifications\Notification;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use Illuminate\Support\Facades\DB;

class OrdersTable
{
    private const STATUS_LABELS = [
        'menunggu_pembayaran' => 'Menunggu Pembayaran',
        'menunggu_konfirmasi' => 'Menunggu Konfirmasi',
        'dibayar' => 'Dibayar',
        'diproses' => 'Diproses',
        'dikirim' => 'Dikirim',
        'tiba' => 'Tiba',
        'selesai' => 'Selesai',
        'cancellation_requested' => 'Menunggu Pembatalan',
        'pending_cancellation' => 'Menunggu Pembatalan (lama)',
        'dibatalkan' => 'Dibatalkan',
    ];

    public static function configure(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('id')
                    ->label('No. Pesanan')
                    ->formatStateUsing(fn ($state) => "#{$state}")
                    ->sortable()
                    ->searchable(),
                TextColumn::make('nama_penerima')
                    ->label('Nama Pelanggan')
                    ->searchable()
                    ->sortable(),
                TextColumn::make('created_at')
                    ->label('Waktu Pesan')
                    ->dateTime('d M Y, H:i')
                    ->sortable(),
                TextColumn::make('payment_status')
                    ->label('Status Pembayaran')
                    ->badge()
                    ->formatStateUsing(fn (?string $state): string => match ($state) {
                        'lunas', 'paid' => 'Lunas',
                        'belum_bayar', 'unpaid', null => 'Belum Bayar',
                        default => ucfirst((string) $state),
                    })
                    ->color(fn (?string $state): string => match ($state) {
                        'lunas', 'paid' => 'success',
                        'belum_bayar', 'unpaid', null => 'warning',
                        default => 'gray',
                    })
                    ->sortable(),
                TextColumn::make('status')
                    ->label('Status Pesanan')
                    ->badge()
                    ->formatStateUsing(fn (?string $state): string => self::STATUS_LABELS[$state] ?? ucfirst((string) $state))
                    ->color(fn (?string $state): string => match ($state) {
                        'menunggu_pembayaran', 'menunggu_konfirmasi', 'cancellation_requested', 'pending_cancellation' => 'warning',
                        'dibayar', 'diproses' => 'info',
                        'dikirim' => 'primary',
                        'tiba' => 'warning',
                        'selesai' => 'success',
                        'dibatalkan' => 'danger',
                        default => 'gray',
                    })
                    ->sortable(),
                TextColumn::make('total_harga')
                    ->label('Total Belanja')
                    ->money('IDR', locale: 'id')
                    ->sortable(),
                TextColumn::make('courier.nama')
                    ->label('Kurir')
                    ->sortable(),
                TextColumn::make('tracking_number')
                    ->label('No. Resi')
                    ->placeholder('-')
                    ->searchable(),
                TextColumn::make('dikirim_at')
                    ->label('Waktu Kirim')
                    ->dateTime('d M Y, H:i')
                    ->placeholder('-')
                    ->sortable(),
                TextColumn::make('selesai_at')
                    ->label('Waktu Selesai')
                    ->dateTime('d M Y, H:i')
                    ->placeholder('-')
                    ->sortable(),
            ])
            ->defaultSort('created_at', 'desc')
            ->poll('10s')
            ->filters([
                SelectFilter::make('status')
                    ->label('Status Pesanan')
                    ->options(self::STATUS_LABELS),
                SelectFilter::make('payment_status')
                    ->label('Status Pembayaran')
                    ->options([
                        'lunas' => 'Lunas',
                        'belum_bayar' => 'Belum Bayar',
                    ]),
            ])
            ->recordActions([
                ViewAction::make()
                    ->label('Detail')
                    ->icon('heroicon-o-eye')
                    ->color('gray'),

                Action::make('setujuiPembatalan')
                    ->label('Setujui Batal')
                    ->icon('heroicon-o-check-circle')
                    ->color('warning')
                    ->requiresConfirmation()
                    ->modalHeading('Setujui Permintaan Pembatalan?')
                    ->modalDescription(fn (Order $record): string => 'Alasan pelanggan: '.($record->cancellation_reason ?: '-')
                        .'. Menyetujui belum membatalkan pesanan; pelanggan masih harus melakukan konfirmasi akhir.')
                    ->visible(fn (Order $record): bool => $record->status === 'cancellation_requested' && ! $record->cancellation_admin_approved_at)
                    ->action(function (Order $record): void {
                        DB::transaction(function () use ($record): void {
                            $locked = Order::lockForUpdate()->findOrFail($record->id);
                            if ($locked->status !== 'cancellation_requested' || $locked->cancellation_admin_approved_at !== null) {
                                return;
                            }
                            $history = is_array($locked->cancellation_history) ? $locked->cancellation_history : [];
                            $history[] = ['by' => 'admin', 'action' => 'approved', 'at' => now()->toIso8601String()];
                            $locked->update([
                                'cancellation_admin_approved_at' => now(),
                                'cancellation_history' => $history,
                            ]);
                            AppNotification::notifyUser(
                                (int) $locked->customer_id,
                                'Pembatalan Disetujui Admin',
                                "Permintaan pembatalan pesanan {$locked->nomor_pesanan} disetujui. Silakan lakukan konfirmasi akhir di detail pesanan.",
                                'order',
                                $locked->id,
                            );
                        });
                        Notification::make()
                            ->title('Pembatalan disetujui admin. Menunggu konfirmasi akhir pelanggan.')
                            ->success()
                            ->send();
                    }),

                Action::make('tolakPembatalan')
                    ->label('Tolak Batal')
                    ->icon('heroicon-o-x-circle')
                    ->color('danger')
                    ->visible(fn (Order $record): bool => $record->status === 'cancellation_requested')
                    ->schema([
                        Textarea::make('reason')
                            ->label('Alasan Penolakan')
                            ->required()
                            ->rows(3),
                    ])
                    ->action(function (Order $record, array $data): void {
                        $reason = trim((string) ($data['reason'] ?? ''));
                        if ($reason === '') {
                            Notification::make()->title('Alasan penolakan wajib diisi.')->danger()->send();

                            return;
                        }
                        DB::transaction(function () use ($record, $reason): void {
                            $locked = Order::lockForUpdate()->findOrFail($record->id);
                            if ($locked->status !== 'cancellation_requested') {
                                return;
                            }
                            $history = is_array($locked->cancellation_history) ? $locked->cancellation_history : [];
                            $previousStatus = $locked->cancellation_previous_status;
                            if ($previousStatus === null) {
                                foreach (array_reverse($history) as $entry) {
                                    if (($entry['action'] ?? null) === 'requested' && isset($entry['previous_status'])) {
                                        $previousStatus = $entry['previous_status'];
                                        break;
                                    }
                                }
                            }
                            $restoreStatus = in_array($previousStatus, Order::CANCELLATION_ELIGIBLE_STATUSES, true)
                                ? $previousStatus
                                : 'menunggu_pembayaran';
                            $history[] = ['by' => 'admin', 'action' => 'rejected', 'reason' => $reason, 'at' => now()->toIso8601String()];
                            $locked->update([
                                'status' => $restoreStatus,
                                'cancellation_admin_approved_at' => null,
                                'cancellation_rejected_by' => 'admin',
                                'cancellation_rejected_reason' => $reason,
                                'cancellation_history' => $history,
                            ]);
                            AppNotification::notifyUser(
                                (int) $locked->customer_id,
                                'Permintaan Pembatalan Ditolak',
                                "Permintaan pembatalan pesanan {$locked->nomor_pesanan} ditolak admin. Alasan: {$reason}",
                                'order',
                                $locked->id,
                            );
                        });
                        Notification::make()->title('Permintaan pembatalan ditolak.')->warning()->send();
                    }),

                Action::make('prosesPesanan')
                    ->label('Proses Pesanan')
                    ->icon('heroicon-o-arrow-path')
                    ->color('info')
                    ->visible(fn (Order $record): bool => $record->status === 'dibayar')
                    ->requiresConfirmation()
                    ->modalHeading('Proses Pesanan')
                    ->modalDescription('Apakah Anda yakin ingin mulai memproses pesanan ini?')
                    ->action(function (Order $record) {
                        $record->update(['status' => 'diproses']);
                        Notification::make()->title('Pesanan Diproses')->success()->send();
                    }),

                Action::make('tandaiDikemas')
                    ->label('Tandai Dikemas')
                    ->icon('heroicon-o-archive-box')
                    ->color('info')
                    ->visible(fn (Order $record): bool => $record->status === 'diproses' && $record->packed_at === null)
                    ->requiresConfirmation()
                    ->modalHeading('Tandai Pesanan Dikemas')
                    ->modalDescription('Pesanan telah dikemas dan siap diserahkan kepada kurir?')
                    ->action(function (Order $record) {
                        $record->update(['packed_at' => now()]);
                        Notification::make()->title('Pesanan Ditandai Dikemas')->success()->send();
                    }),

                Action::make('perbaruiPengiriman')
                    ->label('Resi & Catatan')
                    ->icon('heroicon-o-clipboard-document-list')
                    ->color('gray')
                    ->schema([
                        TextInput::make('tracking_number')
                            ->label('Nomor Resi / Tracking')
                            ->maxLength(100)
                            ->default(fn (Order $record): ?string => $record->tracking_number),
                        Textarea::make('shipping_note')
                            ->label('Catatan Pengiriman')
                            ->rows(3)
                            ->maxLength(1000)
                            ->default(fn (Order $record): ?string => $record->shipping_note),
                    ])
                    ->action(function (Order $record, array $data): void {
                        $tracking = trim((string) ($data['tracking_number'] ?? ''));
                        $note = trim((string) ($data['shipping_note'] ?? ''));
                        $record->update([
                            'tracking_number' => $tracking === '' ? null : $tracking,
                            'shipping_note' => $note === '' ? null : $note,
                        ]);
                        Notification::make()->title('Informasi pengiriman diperbarui.')->success()->send();
                    }),

                Action::make('kirimPesanan')
                    ->label('Kirim Pesanan')
                    ->icon('heroicon-o-truck')
                    ->color('success')
                    ->visible(fn (Order $record): bool => $record->status === 'diproses')
                    ->requiresConfirmation()
                    ->modalHeading('Kirim Pesanan')
                    ->modalDescription('Apakah Anda yakin ingin mengirim pesanan ini?')
                    ->action(function (Order $record) {
                        $record->update([
                            'status' => 'dikirim',
                            'dikirim_at' => now(),
                        ]);

                        $seconds = (int) config('delivery.seconds', 5);
                        if (config('delivery.enabled', true)) {
                            DeliverOrderSimulation::dispatch($record->id)->delay(now()->addSeconds($seconds));
                        }

                        Notification::make()
                            ->title('Pesanan Dikirim')
                            ->body("Status akan berubah menjadi 'tiba' dalam {$seconds} detik.")
                            ->success()
                            ->send();
                    }),
            ])
            ->toolbarActions([]);
    }
}
