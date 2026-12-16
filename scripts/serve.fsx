// Previews the site on http://127.0.0.1:8080/, as Suave apps would serve it.
//   dotnet fsi scripts/serve.fsx      (from the top of the repository)
#r "nuget: Suave, 4.5.0"
#load "../App.fs"

open Suave

printfn "Serving %s on http://127.0.0.1:8080/" App.contentDir
startWebServer defaultConfig App.app