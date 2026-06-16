use tracing_subscriber::{EnvFilter, FmtSubscriber};

#[flutter_rust_bridge::frb(sync)]
pub fn init_rust_telemetry() {
    // Only initialize once
    let subscriber = FmtSubscriber::builder()
        .with_env_filter(EnvFilter::from_default_env()
            .add_directive("rust_lib_app=debug".parse().unwrap()))
        .finish();

    // Ignore failure if already initialized
    let _ = tracing::subscriber::set_global_default(subscriber);
    
    tracing::info!("Rust Telemetry Platform Initialized");
}
