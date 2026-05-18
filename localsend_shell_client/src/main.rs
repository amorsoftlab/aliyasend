use std::env;
use std::fs::OpenOptions;
use std::io::Write;

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() < 2 {
        eprintln!("Usage: localsend_shell_client.exe <file_path>");
        std::process::exit(1);
    }
    let file_path = &args[1];
    
    // Connect to the named pipe
    let pipe_path = r"\\.\pipe\localsend_service_pipe";
    match OpenOptions::new().write(true).open(pipe_path) {
        Ok(mut pipe) => {
            let message = format!("SEND_FILE:{}", file_path);
            if let Err(e) = pipe.write_all(message.as_bytes()) {
                eprintln!("Failed to write to pipe: {}", e);
                std::process::exit(1);
            } else {
                println!("Successfully sent '{}' to LocalSend service.", file_path);
            }
        }
        Err(e) => {
            eprintln!("Failed to connect to LocalSend service (is it running?): {}", e);
            std::process::exit(1);
        }
    }
}
