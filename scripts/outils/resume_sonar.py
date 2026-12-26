"""Résumé en clair d'une analyse SonarQube Cloud : conditions refusées, puis bugs, failles et points à vérifier.

Usage : SONAR_TOKEN=… python3 scripts/outils/resume_sonar.py CLE_DU_PROJET
"""
import json, os, sys, urllib.parse, urllib.request

CLE = sys.argv[1]


def lire(chemin, **q):
    r = urllib.request.Request("https://sonarcloud.io/api/" + chemin + "?" + urllib.parse.urlencode(q),
                               headers={"Authorization": "Bearer " + os.environ["SONAR_TOKEN"]})
    return json.load(urllib.request.urlopen(r, timeout=30))


def ou(x):
    return x["component"].split(":", 1)[-1] + ":" + str(x.get("line", "-"))


print("\n=== Résumé ===")
etat = lire("qualitygates/project_status", projectKey=CLE)["projectStatus"]
print("Note de qualité :", etat["status"])
for c in etat["conditions"]:
    print(" ", c["status"], c["metricKey"], "obtenu", c.get("actualValue", "?"), "limite", c.get("errorThreshold", "?"))
r = lire("issues/search", componentKeys=CLE, resolved="false", ps=1, facets="types,severities")
for f in r["facets"]:
    print(f["property"], {v["val"]: v["count"] for v in f["values"]})
m = lire("measures/component", component=CLE, metricKeys="ncloc_language_distribution,new_coverage,security_rating,reliability_rating,sqale_rating")
for x in m["component"]["measures"]:
    print(x["metric"], x.get("value", x.get("period", {}).get("value")))
r = lire("issues/search", componentKeys=CLE, resolved="false", types="BUG,VULNERABILITY", ps=100)
for x in r["issues"]:
    print(x["type"], x["severity"], x["rule"], ou(x), "|", x["message"])
r = lire("hotspots/search", projectKey=CLE, status="TO_REVIEW", ps=100)
print("Points à vérifier :", r["paging"]["total"])
for x in r["hotspots"]:
    print(x["vulnerabilityProbability"], x["securityCategory"], ou(x), "|", x["message"])
