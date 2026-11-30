<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class HttpsTest extends TestCase
{
    use RefreshDatabase;

    public function test_production_rejects_plain_http_and_allows_https(): void
    {
        $this->app['env'] = 'production';

        $this->getJson('/api/sync/pull')->assertStatus(400);

        $this->withHeader('X-Forwarded-Proto', 'https')
            ->getJson('/api/sync/pull')
            ->assertOk();
    }

    public function test_trusted_proxies_come_from_config_so_they_survive_config_cache(): void
    {
        $this->app['env'] = 'production';
        config(['trustedproxy.proxies' => '10.0.0.5']);

        $this->withServerVariables(['REMOTE_ADDR' => '10.0.0.5'])
            ->withHeader('X-Forwarded-Proto', 'https')
            ->getJson('/api/sync/pull')
            ->assertOk();
    }

    public function test_health_check_stays_available_over_plain_http(): void
    {
        $this->app['env'] = 'production';

        $this->get('/up')->assertOk();
    }
}
