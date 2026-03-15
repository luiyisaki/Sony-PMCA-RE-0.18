import SwiftUI
import AppKit
import Foundation

@main
struct SonyMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .commands {
            CommandGroup(replacing: .newItem, addition: { })
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        
        if let window = NSApp.windows.first {
            window.title = "Sony Camera Mac Hack"
            // Configure window if needed
        }
    }
}

struct ContentView: View {
    @State private var outputText = "Welcome to Sony Camera Hack - Mac Edition\n\nInstructions:\n1. Turn on your Sony camera.\n2. Go to the USB settings on the camera and set it to MTP or Auto mode.\n3. Connect the camera to your Mac via USB.\n4. Make sure your camera has a fully charged battery.\n\n⚠️ Disclaimer: Use at your own risk.\n\n"
    @State private var isRunning = false
    @State private var showingWarning = false
    
    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Image(systemName: "camera.macro")
                    .font(.system(size: 40))
                    .foregroundColor(.accentColor)
                Text("Sony PMCA Hack")
                    .font(.largeTitle)
                    .fontWeight(.bold)
            }
            .padding(.top, 10)
            
            Text("Install OpenMemories: Tweak directly to your connected camera.")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            HStack(spacing: 15) {
                Button(action: { showingWarning = true }) {
                    Text(isRunning ? "Processing..." : "Install OpenMemories: Tweak")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(isRunning ? Color.gray : Color.blue)
                        .cornerRadius(10)
                }
                .disabled(isRunning)
                .buttonStyle(PlainButtonStyle())
                .alert(isPresented: $showingWarning) {
                    Alert(
                        title: Text("Safety Warning"),
                        message: Text("This action modifies your camera's firmware. \nMake sure your camera has sufficient battery and the USB cable is securely connected. Do not disconnect during the process.\n\nDo you want to proceed?"),
                        primaryButton: .destructive(Text("Install")) {
                            runCommand(args: ["install", "-a", "com.github.ma1co.openmemories.tweak"])
                        },
                        secondaryButton: .cancel()
                    )
                }
                
                Button(action: { runCommand(args: ["info"]) }) {
                    Text("Get Camera Info")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(isRunning ? Color.gray : Color.purple)
                        .cornerRadius(10)
                }
                .disabled(isRunning)
                .buttonStyle(PlainButtonStyle())
            }
            
            ScrollView {
                Text(outputText)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(NSColor.textBackgroundColor))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
            )
        }
        .padding(30)
        .frame(width: 600, height: 600)
    }
    
    func runCommand(args: [String]) {
        isRunning = true
        outputText += "\n> Requesting Administrator privileges...\n"
        
        // let scriptPath = "/Users/luiggihidalgo/Documents/Antigravity/Sony-PMCA-RE-0.18/pmca-console.py"
        let argsString = args.joined(separator: " ")
        let logFile = "/tmp/pmca_output.log"
        
        // Limpiamos o creamos el archivo de log temporal
        FileManager.default.createFile(atPath: logFile, contents: nil, attributes: nil)
        
        // Usamos un proceso 'tail' para leer el archivo mientras el script lo escribe
        let tailTask = Process()
        tailTask.executableURL = URL(fileURLWithPath: "/usr/bin/tail")
        tailTask.arguments = ["-f", "-n", "+1", logFile]
        
        let pipe = Pipe()
        tailTask.standardOutput = pipe
        
        let fileHandle = pipe.fileHandleForReading
        fileHandle.readabilityHandler = { handle in
            let data = handle.availableData
            if data.count > 0, let str = String(data: data, encoding: .utf8) {
                DispatchQueue.main.async {
                    self.outputText += str
                }
            }
        }
        
        do {
            try tailTask.run()
        } catch {
            print("Error starting tailTask")
        }
        
        DispatchQueue.global(qos: .userInitiated).async {
            // Copiamos pmca a /tmp para evitar problemas de permisos de macOS (TCC) con "do shell script" en la carpeta Documents
            let tmpDir = "/tmp/pmcadir"
            let sourceDir = "/Users/luiggihidalgo/Documents/Antigravity/Sony-PMCA-RE-0.18"
            
            // Usamos Process nativo de Swift (que sí tiene permisos para leer Documents) para copiar los archivos
            let copyTask = Process()
            copyTask.executableURL = URL(fileURLWithPath: "/bin/cp")
            copyTask.arguments = ["-R", "\(sourceDir)/", tmpDir]
            try? copyTask.run()
            copyTask.waitUntilExit()
            
            // Now we execute from /tmp/pmcadir
            // let targetScriptPath = "\(tmpDir)/pmca-console.py"
            
            // BASH command to execute pmca-console.py and redirect output
            let shCommand = "export PATH=\"/opt/homebrew/bin:/usr/local/bin:$PATH\"; cd \"\(tmpDir)\"; python3 -u pmca-console.py \(argsString) > \"\(logFile)\" 2>&1"
            let escapedShCommand = shCommand.replacingOccurrences(of: "\"", with: "\\\"")
            
            // Usamos AppleScript para pedírselo a macOS con interfaz gráfica nativa
            let appleScriptSource = "do shell script \"\(escapedShCommand)\" with administrator privileges"
            var errorDict: NSDictionary? = nil
            
            if let appleScript = NSAppleScript(source: appleScriptSource) {
                appleScript.executeAndReturnError(&errorDict)
                
                // Le damos unos milisegundos a 'tail' para que atrape la última línea
                Thread.sleep(forTimeInterval: 0.5)
                
                DispatchQueue.main.async {
                    // Detener la lectura del log temporal
                    fileHandle.readabilityHandler = nil
                    tailTask.terminate()
                    
                    if let error = errorDict {
                        if let errorStr = error["NSAppleScriptErrorMessage"] as? String {
                            self.outputText += "\n> Event: \(errorStr)\n"
                        } else {
                            self.outputText += "\n> Cancelled or unknown error occurred.\n"
                        }
                    } else {
                        self.outputText += "\n> Process finished.\n"
                    }
                    self.isRunning = false
                }
            } else {
                DispatchQueue.main.async {
                    fileHandle.readabilityHandler = nil
                    tailTask.terminate()
                    self.outputText += "\n> Internal error initializing Administrator request.\n"
                    self.isRunning = false
                }
            }
        }
    }
}
