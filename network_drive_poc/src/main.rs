use dav_server::{localfs::LocalFs, DavHandler};
use hyper::{service::make_service_fn, service::service_fn, Server};
use std::convert::Infallible;
use std::net::SocketAddr;
use std::process::Command;
use std::sync::Arc;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::windows::named_pipe::{NamedPipeServer, ServerOptions};

const PIPE_NAME: &str = r"\\.\pipe\localsend_service_pipe";

async fn handle_ipc_client(mut server: NamedPipeServer) {
    let mut buffer = [0; 1024];
    loop {
        // Wait for the client to connect
        match server.read(&mut buffer).await {
            Ok(0) => break, // Connection closed
            Ok(n) => {
                let msg = String::from_utf8_lossy(&buffer[..n]);
                println!("\n📦 [IPC] Received Context Menu action: {}", msg);
                
                // Here we would typically send this to the Flutter UI
                // via a websocket, flutter_rust_bridge, or HTTP API.
                
                let response = format!("ACK: Received {} bytes", n);
                if let Err(e) = server.write_all(response.as_bytes()).await {
                    eprintln!("Failed to write to IPC pipe: {}", e);
                    break;
                }
            }
            Err(e) => {
                eprintln!("Failed to read from IPC pipe: {}", e);
                break;
            }
        }
    }
}

async fn start_ipc_server() {
    println!("Starting IPC Named Pipe server at {}", PIPE_NAME);
    
    loop {
        let server = match ServerOptions::new().first_pipe_instance(true).create(PIPE_NAME) {
            Ok(server) => server,
            Err(_) => {
                match ServerOptions::new().first_pipe_instance(false).create(PIPE_NAME) {
                    Ok(s) => s,
                    Err(e2) => {
                        eprintln!("Failed to create named pipe: {:?}", e2);
                        tokio::time::sleep(tokio::time::Duration::from_secs(1)).await;
                        continue;
                    }
                }
            }
        };
        
        match server.connect().await {
            Ok(_) => {
                tokio::spawn(async move {
                    handle_ipc_client(server).await;
                });
            }
            Err(e) => {
                eprintln!("Failed to connect client to named pipe: {}", e);
            }
        }
    }
}

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    env_logger::init();

    // 1. Start IPC Server in background
    tokio::spawn(async {
        start_ipc_server().await;
    });

    // 2. Start WebDAV Server
    let dir = std::env::current_dir()?;
    println!("Starting WebDAV server at http://127.0.0.1:8080");
    println!("Serving directory: {:?}", dir);

    let dav_server = DavHandler::builder()
        .filesystem(LocalFs::new(dir, false, false, false))
        .locksystem(dav_server::memls::MemLs::new())
        .build_handler();

    let dav_server = Arc::new(dav_server);
    let make_service = make_service_fn(move |_| {
        let dav_server = dav_server.clone();
        async move {
            Ok::<_, Infallible>(service_fn(move |req| {
                let dav_server = dav_server.clone();
                async move { Ok::<_, Infallible>(dav_server.handle(req).await) }
            }))
        }
    });

    let addr = SocketAddr::from(([127, 0, 0, 1], 8080));
    let server = Server::bind(&addr).serve(make_service);

    // 3. Auto-Mount Network Drive
    tokio::spawn(async {
        tokio::time::sleep(tokio::time::Duration::from_secs(2)).await;
        println!("Attempting to mount WebDAV server to L: drive...");
        let output = Command::new("net")
            .args(["use", "L:", r"\\127.0.0.1@8080\DavWWWRoot"])
            .output()
            .expect("Failed to execute net use command");
        if !output.stderr.is_empty() {
            eprintln!("Mount command error: {}", String::from_utf8_lossy(&output.stderr));
        } else {
            println!("✅ Successfully mounted WebDAV as L: drive.");
        }
    });

    if let Err(e) = server.await {
        eprintln!("Server error: {}", e);
    }

    Ok(())
}
