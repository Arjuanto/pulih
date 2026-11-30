<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('reports', function (Blueprint $table): void {
            $table->index(['updated_at', 'id']);
            $table->index(['deleted_at', 'created_at', 'id']);
        });
        Schema::table('admin_sessions', function (Blueprint $table): void {
            $table->index('expires_at');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('admin_sessions', function (Blueprint $table): void {
            $table->dropIndex(['expires_at']);
        });
        Schema::table('reports', function (Blueprint $table): void {
            $table->dropIndex(['updated_at', 'id']);
            $table->dropIndex(['deleted_at', 'created_at', 'id']);
        });
    }
};
