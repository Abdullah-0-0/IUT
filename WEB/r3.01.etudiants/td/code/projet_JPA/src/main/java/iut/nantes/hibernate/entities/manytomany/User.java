package iut.nantes.hibernate.entities.manytomany;

import jakarta.persistence.*;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.Set;

@Entity
@Table(name = "iut.nantes.hibernate.entities.manytomany.User")
public class User {
    private String nom ;
    @ManyToMany(mappedBy = "users")
    private Set<Product>  produits = new HashSet<Product>();

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    public User(String nom){
        this.nom = nom;
    }

    public Integer getId(){
        return id;
    }
    public Set<Product> getProducts(){
        return produits ;
    }

    public String getUsername(){
        return this.nom;
    }

}
