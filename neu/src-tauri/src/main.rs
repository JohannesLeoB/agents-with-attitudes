use tauri::Manager;

#[tauri::command]
fn save_file(app: tauri::AppHandle, name: String, bytes: Vec<u8>) -> Result<String, String> {
    let folder = app.path().download_dir().map_err(|e| e.to_string())?;
    let wanted = std::path::Path::new(&name);
    let file = wanted.file_name().ok_or("kein Dateiname")?;
    let stem = std::path::Path::new(file).file_stem().unwrap_or(file).to_string_lossy().into_owned();
    let ending = wanted.extension().map(|e| format!(".{}", e.to_string_lossy())).unwrap_or_default();
    let mut target = folder.join(file);
    let mut number = 2;
    while target.exists() {
        target = folder.join(format!("{stem} {number}{ending}"));
        number += 1;
    }
    std::fs::write(&target, bytes).map_err(|e| e.to_string())?;
    Ok(target.display().to_string())
}

#[tauri::command]
fn print_page(window: tauri::WebviewWindow) -> Result<(), String> {
    window.print().map_err(|e| e.to_string())
}

fn main() {
    tauri::Builder::default()
        .invoke_handler(tauri::generate_handler![save_file, print_page])
        .run(tauri::generate_context!())
        .expect("start failed");
}
