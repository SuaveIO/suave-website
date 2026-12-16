module App

open System.IO
open Suave
open Suave.Filters
open Suave.Operators
open Suave.Writers

type private Marker = class end

/// The site's files: published next to this assembly on Suave apps, or the
/// content folder of the current directory when previewing (scripts/serve.fsx).
let contentDir =
  let besideAssembly =
    match typeof<Marker>.Assembly.Location with
    | "" -> None
    | location -> Some (Path.Combine(Path.GetDirectoryName location, "content"))
  match besideAssembly with
  | Some dir when Directory.Exists dir -> dir
  | _ -> Path.GetFullPath "content"

let private file (relative : string) : WebPart =
  Files.file (Path.Combine(contentDir, relative))

/// The site, as Suave apps serves it: the platform runs `app`.
let app : WebPart =
  choose [
    path "/" >=> file "index.html"
    path "/docs/" >=> file "docs/index.html"
    path "/docs/recipes/" >=> file "docs/recipes/index.html"
    path "/reference" >=> Redirection.redirect "/reference/"
    path "/reference/" >=> file "reference/index.html"
    Files.browse contentDir
  ]
  >=> setHeader "Cache-Control" "public, max-age=3600"
  >=> setHeader "X-Content-Type-Options" "nosniff"
  >=> setHeader "X-Frame-Options" "SAMEORIGIN"