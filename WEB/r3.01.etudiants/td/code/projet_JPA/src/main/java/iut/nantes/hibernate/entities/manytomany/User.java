package iut.nantes.hibernate.entities.manytomany;

import iut.nantes.hibernate.entities.manytomany.Product;
import jakarta.persistence.*;

import java.util.HashSet;
import java.util.Set;

@Entity
@Table(name = "iut.nantes.hibernate.entities.manytomany.User")
public class User {
    private String nom ;

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id ;

    @ManyToMany(mappedBy = "users")
    private Set<Product> products = new HashSet<>();
    public User(String nom){
        this.nom = nom;

    }

    public Integer getId(){
        return id;
    }
    public Set<Product> getProducts(){
        return products;
    }
    public String getUsername(){
        return this.nom;
    }
}
